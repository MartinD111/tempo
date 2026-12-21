package si.sekcijsko.sekcijsko_merjenje.core

import android.Manifest.permission.*
import android.content.Context
import android.content.pm.PackageManager
import android.location.LocationManager
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability

internal fun Context.has(permission: String) =
    checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

internal fun Context.hasPlayServices() =
    GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(this) == ConnectionResult.SUCCESS

internal fun Context.canLocate() =
    getSystemService(LocationManager::class.java).isLocationEnabled && has(ACCESS_FINE_LOCATION)

internal fun Context.canWake() = canLocate() && has(ACCESS_BACKGROUND_LOCATION) && hasPlayServices()
