package org.localsend.localsend_app

import android.annotation.SuppressLint
import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel

/// Connects devices without a router: this phone opens a hotspot, and other devices join it.
class DirectConnection(
    context: Context,
    private val onNetworkChanged: (rebound: Boolean) -> Unit,
    private val onHotspotStopped: () -> Unit,
) {
    private val wifiManager = context.getSystemService(Context.WIFI_SERVICE) as WifiManager
    private val connectivityManager = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
    private val handler = Handler(Looper.getMainLooper())

    private var reservation: WifiManager.LocalOnlyHotspotReservation? = null
    private var starting = false

    private var wifi: Network? = null
    private var defaultCapabilities: NetworkCapabilities? = null
    private var bound: Network? = null

    private val wifiCallback = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) {
            wifi = network
            updateBinding()
            onNetworkChanged(false)
        }

        override fun onLost(network: Network) {
            if (wifi == network) {
                wifi = null
                updateBinding()
                onNetworkChanged(false)
            }
        }
    }

    private val defaultCallback = object : ConnectivityManager.NetworkCallback() {
        override fun onCapabilitiesChanged(network: Network, networkCapabilities: NetworkCapabilities) {
            defaultCapabilities = networkCapabilities
            updateBinding()
        }

        override fun onLost(network: Network) {
            defaultCapabilities = null
            updateBinding()
        }
    }

    init {
        // A hotspot has no internet, so the request must not ask for it.
        val request = NetworkRequest.Builder()
            .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
            .removeCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .build()
        connectivityManager.registerNetworkCallback(request, wifiCallback, handler)
        connectivityManager.registerDefaultNetworkCallback(defaultCallback, handler)
    }

    /// Android sends the traffic of a phone that has joined a hotspot without internet over mobile data.
    /// In that case, and only then, the app is bound to the Wi-Fi.
    private fun updateBinding() {
        val default = defaultCapabilities
        val onMobileData = default == null ||
            (default.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) && !default.hasTransport(NetworkCapabilities.TRANSPORT_VPN))
        val target = if (reservation == null && !starting && onMobileData) wifi else null
        if (target == bound) {
            return
        }
        connectivityManager.bindProcessToNetwork(target)
        bound = target
        onNetworkChanged(true)
    }

    @SuppressLint("MissingPermission") // requested by the Dart side
    fun startHotspot(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            result.error("UNSUPPORTED", null, null)
            return
        }
        reservation?.let {
            result.success(describe(it))
            return
        }
        if (starting) {
            result.error("BUSY", null, null)
            return
        }

        starting = true
        updateBinding()
        try {
            wifiManager.startLocalOnlyHotspot(object : WifiManager.LocalOnlyHotspotCallback() {
                override fun onStarted(started: WifiManager.LocalOnlyHotspotReservation) {
                    starting = false
                    reservation = started
                    result.success(describe(started))
                }

                override fun onStopped() {
                    reservation = null
                    updateBinding()
                    onHotspotStopped()
                }

                override fun onFailed(reason: Int) {
                    starting = false
                    updateBinding()
                    result.error("FAILED", "Reason $reason", null)
                }
            }, handler)
        } catch (e: Exception) {
            // SecurityException if a permission is missing or location is off, IllegalStateException if a request is running
            starting = false
            updateBinding()
            result.error("FAILED", e.message, null)
        }
    }

    fun stopHotspot() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            reservation?.close()
        }
        reservation = null
        updateBinding()
    }

    fun dispose() {
        stopHotspot()
        connectivityManager.unregisterNetworkCallback(wifiCallback)
        connectivityManager.unregisterNetworkCallback(defaultCallback)
        connectivityManager.bindProcessToNetwork(null)
    }

    @Suppress("DEPRECATION")
    @SuppressLint("NewApi") // only called with a reservation, which exists since Android 8
    private fun describe(reservation: WifiManager.LocalOnlyHotspotReservation): Map<String, String?> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val config = reservation.softApConfiguration
            mapOf("ssid" to config.ssid, "password" to config.passphrase)
        } else {
            val config = reservation.wifiConfiguration
            mapOf("ssid" to config?.SSID, "password" to config?.preSharedKey)
        }
    }
}
