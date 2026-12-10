package io.github.duong6003.imhere

import android.app.Application

class ImHereApplication : Application() {
    internal val attendanceStore by lazy { AttendanceStore(filesDir) }
}
