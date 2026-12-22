package com.quantum1663.shield

import android.Manifest
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.database.sqlite.SQLiteDatabase
import android.location.Location
import android.location.LocationManager
import android.telephony.SmsManager
import androidx.core.content.ContextCompat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Escalates an expired Get Home Safe check-in without Flutter running.
 *
 * The alarm can fire after Android has killed the app, so this reads the
 * same SQLite database the Dart side writes (shield_app.db), picks the
 * Alert Family recipients with the same rule as `resolveAudience` in Dart,
 * and texts them the trip details and last known location.
 *
 * The deadline row is deleted first as a claim: whichever side (this
 * receiver or the Dart timer) deletes it sends the alert, so the circle is
 * never texted twice.
 */
object MissedCheckInEscalator {
    private const val databaseName = "shield_app.db"
    private const val deadlineKey = "activeCheckInDeadline"
    private val journeyKeys = listOf(
        "activeJourneyDestination",
        "activeJourneyRouteNote",
        "activeJourneyVehicleDetails",
        "activeJourneyStartedAt",
        "activeJourneyExpectedArrival",
    )

    sealed class Result {
        /** Nothing to do: the trip was already closed or handled by the app. */
        object NotActive : Result()

        /** SMS permission or contacts are missing; the user must open the app. */
        object NeedsApp : Result()

        data class Sent(val delivered: Int, val failed: List<String>) : Result()
    }

    private data class Contact(val id: Long, val name: String, val phone: String)

    fun escalate(context: Context): Result {
        val dbFile = context.getDatabasePath(databaseName)
        if (!dbFile.exists()) {
            return Result.NotActive
        }
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.SEND_SMS)
            != PackageManager.PERMISSION_GRANTED
        ) {
            return Result.NeedsApp
        }

        val db = SQLiteDatabase.openDatabase(
            dbFile.path,
            null,
            SQLiteDatabase.OPEN_READWRITE,
        )
        try {
            val recipients = loadRecipients(db)
            if (recipients.isEmpty()) {
                return Result.NeedsApp
            }

            val journey = loadSettings(db, journeyKeys)

            // Claim the check-in. If the app already handled it, stop here.
            val claimed = db.delete("app_settings", "key = ?", arrayOf(deadlineKey))
            if (claimed == 0) {
                return Result.NotActive
            }
            db.delete(
                "app_settings",
                "key IN (${journeyKeys.joinToString(",") { "?" }})",
                journeyKeys.toTypedArray(),
            )

            val locationText = lastKnownLocationText(context)
            val message = buildMessage(journey, locationText)
            val smsManager = smsManager(context)
            val failed = mutableListOf<String>()
            var delivered = 0
            for (contact in recipients) {
                try {
                    val parts = smsManager.divideMessage(message)
                    smsManager.sendMultipartTextMessage(contact.phone, null, parts, null, null)
                    delivered++
                } catch (_: Exception) {
                    failed.add(contact.name)
                }
            }

            recordIncident(db, delivered, failed, locationText)
            return Result.Sent(delivered, failed)
        } finally {
            db.close()
        }
    }

    /** Same rule as `resolveAudience(AlertKind.alertFamily)` in Dart. */
    private fun loadRecipients(db: SQLiteDatabase): List<Contact> {
        val circleMembers = mutableSetOf<Long>()
        if (tableExists(db, "safety_circles")) {
            db.rawQuery(
                "SELECT m.contact_id FROM circle_members m " +
                    "JOIN safety_circles c ON c.id = m.circle_id " +
                    "WHERE c.use_alert_family = 1",
                null,
            ).use { cursor ->
                while (cursor.moveToNext()) {
                    circleMembers.add(cursor.getLong(0))
                }
            }
        }

        val contacts = mutableListOf<Contact>()
        db.rawQuery(
            "SELECT id, name, phone FROM trusted_contacts ORDER BY priority ASC, id ASC",
            null,
        ).use { cursor ->
            while (cursor.moveToNext()) {
                contacts.add(Contact(cursor.getLong(0), cursor.getString(1), cursor.getString(2)))
            }
        }

        return if (circleMembers.isEmpty()) {
            contacts
        } else {
            contacts.filter { it.id in circleMembers }
        }
    }

    private fun loadSettings(db: SQLiteDatabase, keys: List<String>): Map<String, String> {
        val values = mutableMapOf<String, String>()
        db.rawQuery(
            "SELECT key, value FROM app_settings WHERE key IN (${keys.joinToString(",") { "?" }})",
            keys.toTypedArray(),
        ).use { cursor ->
            while (cursor.moveToNext()) {
                values[cursor.getString(0)] = cursor.getString(1)
            }
        }
        return values
    }

    private fun tableExists(db: SQLiteDatabase, table: String): Boolean {
        db.rawQuery(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
            arrayOf(table),
        ).use { cursor ->
            return cursor.moveToFirst()
        }
    }

    private fun lastKnownLocationText(context: Context): String {
        val hasFine = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_FINE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
        val hasCoarse = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_COARSE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
        if (!hasFine && !hasCoarse) {
            return "Location permission denied. Last known location unavailable."
        }

        val manager = context.getSystemService(LocationManager::class.java)
        var best: Location? = null
        try {
            for (provider in manager.getProviders(true)) {
                val location = manager.getLastKnownLocation(provider) ?: continue
                if (best == null || location.time > best.time) {
                    best = location
                }
            }
        } catch (_: SecurityException) {
            return "Location unavailable at the moment."
        }

        val location = best ?: return "Location unavailable at the moment."
        return "Last known location:\n" +
            "Latitude: ${location.latitude}\n" +
            "Longitude: ${location.longitude}\n" +
            "Maps: https://maps.google.com/?q=${location.latitude},${location.longitude}"
    }

    private fun buildMessage(journey: Map<String, String>, locationText: String): String {
        val time = SimpleDateFormat("dd/MM/yyyy HH:mm", Locale.US).format(Date())
        val lines = mutableListOf(
            "MISSED CHECK-IN ALERT",
            "I started Get Home Safe and did not check in on time.",
            "Time: $time",
        )
        journey["activeJourneyDestination"]?.takeIf { it.isNotBlank() }
            ?.let { lines.add("Destination: ${it.trim()}") }
        journey["activeJourneyVehicleDetails"]?.takeIf { it.isNotBlank() }
            ?.let { lines.add("Vehicle: ${it.trim()}") }
        journey["activeJourneyRouteNote"]?.takeIf { it.isNotBlank() }
            ?.let { lines.add("Route note: ${it.trim()}") }
        lines.add(locationText)
        lines.add("What to do now:")
        lines.add("1. Call me immediately.")
        lines.add("2. If I do not respond, escalate to 112 and contact the rest of my trusted circle.")
        return lines.joinToString("\n")
    }

    private fun recordIncident(
        db: SQLiteDatabase,
        delivered: Int,
        failed: List<String>,
        locationText: String,
    ) {
        val summary = buildString {
            append("Get Home Safe expired while SHIELD was closed and escalated to Alert Family. ")
            append(if (delivered == 1) "1 trusted contact was alerted." else "$delivered trusted contacts were alerted.")
            if (failed.isNotEmpty()) {
                append(" Could not reach ${failed.take(2).joinToString(", ")}")
                append(if (failed.size > 2) ", and others." else ".")
            }
        }
        val createdAt = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US).format(Date())
        db.insert(
            "incident_logs",
            null,
            ContentValues().apply {
                put("mode", "Get Home Safe")
                put("summary", summary)
                put("location_text", locationText)
                put("created_at", createdAt)
            },
        )
    }

    @Suppress("DEPRECATION")
    private fun smsManager(context: Context): SmsManager {
        return if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.S) {
            context.getSystemService(SmsManager::class.java)
        } else {
            SmsManager.getDefault()
        }
    }
}
