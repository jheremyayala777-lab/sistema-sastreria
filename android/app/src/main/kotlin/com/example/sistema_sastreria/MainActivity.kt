
package com.example.sistema_sastreria

import android.Manifest
import android.content.ContentValues
import android.content.pm.PackageManager
import android.provider.CalendarContract
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {

    private val channelName = "sistema_sastreria/calendar"
    private val permissionRequestCode = 1001

    private var pendingResult: MethodChannel.Result? = null
    private var pendingAction: (() -> Unit)? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        ).setMethodCallHandler { call, result ->

            when (call.method) {
                "getCalendars" -> {
                    executeWithPermission(result) {
                        result.success(getCalendars())
                    }
                }

                "insertEvent" -> {
                    executeWithPermission(result) {
                        try {
                            val calendarId =
                                call.argument<Number>("calendarId")?.toLong()
                            val title = call.argument<String>("title")
                            val description =
                                call.argument<String>("description") ?: ""
                            val start =
                                call.argument<Number>("start")?.toLong()
                            val end =
                                call.argument<Number>("end")?.toLong()

                            if (
                                calendarId == null ||
                                title.isNullOrBlank() ||
                                start == null ||
                                end == null ||
                                end <= start
                            ) {
                                result.error(
                                    "INVALID_DATA",
                                    "Datos del evento no válidos",
                                    null
                                )
                                return@executeWithPermission
                            }

                            result.success(
                                insertEvent(
                                    calendarId,
                                    title,
                                    description,
                                    start,
                                    end
                                )
                            )
                        } catch (e: Exception) {
                            result.error(
                                "INSERT_ERROR",
                                e.message ?: "No se pudo crear el evento",
                                null
                            )
                        }
                    }
                }

                "deleteEvent" -> {
                    executeWithPermission(result) {
                        try {
                            val eventId = call.argument<String>("eventId")

                            if (eventId.isNullOrBlank()) {
                                result.error(
                                    "INVALID_DATA",
                                    "ID del evento no válido",
                                    null
                                )
                                return@executeWithPermission
                            }

                            result.success(deleteEvent(eventId))
                        } catch (e: Exception) {
                            result.error(
                                "DELETE_ERROR",
                                e.message ?: "No se pudo eliminar el evento",
                                null
                            )
                        }
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun executeWithPermission(
        result: MethodChannel.Result,
        action: () -> Unit
    ) {
        if (hasCalendarPermission()) {
            action()
            return
        }

        if (pendingResult != null) {
            result.error(
                "PERMISSION_PENDING",
                "Ya existe una solicitud de permisos pendiente",
                null
            )
            return
        }

        pendingResult = result
        pendingAction = action

        ActivityCompat.requestPermissions(
            this,
            arrayOf(
                Manifest.permission.READ_CALENDAR,
                Manifest.permission.WRITE_CALENDAR
            ),
            permissionRequestCode
        )
    }

    private fun hasCalendarPermission(): Boolean {
        val read = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.READ_CALENDAR
        ) == PackageManager.PERMISSION_GRANTED

        val write = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.WRITE_CALENDAR
        ) == PackageManager.PERMISSION_GRANTED

        return read && write
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(
            requestCode,
            permissions,
            grantResults
        )

        if (requestCode == permissionRequestCode) {
            val result = pendingResult
            val action = pendingAction

            pendingResult = null
            pendingAction = null

            if (hasCalendarPermission()) {
                action?.invoke()
            } else {
                result?.error(
                    "PERMISSION_DENIED",
                    "Se necesitan permisos de calendario",
                    null
                )
            }
        }
    }

    private fun getCalendars(): List<Map<String, Any?>> {
        val calendars = mutableListOf<Map<String, Any?>>()

        val projection = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.CALENDAR_DISPLAY_NAME,
            CalendarContract.Calendars.ACCOUNT_NAME,
            CalendarContract.Calendars.VISIBLE
        )

        contentResolver.query(
            CalendarContract.Calendars.CONTENT_URI,
            projection,
            null,
            null,
            CalendarContract.Calendars.CALENDAR_DISPLAY_NAME + " ASC"
        )?.use { cursor ->

            while (cursor.moveToNext()) {
                calendars.add(
                    mapOf(
                        "id" to cursor.getLong(0),
                        "name" to cursor.getString(1),
                        "account" to cursor.getString(2),
                        "visible" to (cursor.getInt(3) == 1)
                    )
                )
            }
        }

        return calendars
    }

    private fun insertEvent(
        calendarId: Long,
        title: String,
        description: String,
        start: Long,
        end: Long
    ): String? {

        val values = ContentValues().apply {
            put(CalendarContract.Events.CALENDAR_ID, calendarId)
            put(CalendarContract.Events.TITLE, title)
            put(CalendarContract.Events.DESCRIPTION, description)
            put(CalendarContract.Events.DTSTART, start)
            put(CalendarContract.Events.DTEND, end)
            put(
                CalendarContract.Events.EVENT_TIMEZONE,
                TimeZone.getDefault().id
            )
            put(
                CalendarContract.Events.AVAILABILITY,
                CalendarContract.Events.AVAILABILITY_BUSY
            )
        }

        val uri = contentResolver.insert(
            CalendarContract.Events.CONTENT_URI,
            values
        )

        return uri?.lastPathSegment
    }

    private fun deleteEvent(eventId: String): Boolean {
        val deleted = contentResolver.delete(
            CalendarContract.Events.CONTENT_URI,
            "${CalendarContract.Events._ID} = ?",
            arrayOf(eventId)
        )

        return deleted > 0
    }
}
