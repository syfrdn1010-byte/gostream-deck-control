package com.oseecontrol.gostream.gostream_deck_control

import android.content.Context
import android.net.ConnectivityManager
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.net.wifi.WifiManager
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.net.Inet4Address
import java.util.concurrent.ConcurrentHashMap

class MainActivity : FlutterActivity() {
    private val channelName = "com.oseecontrol.gostream/network"
    private var multicastLock: WifiManager.MulticastLock? = null
    private var nsdManager: NsdManager? = null
    private var discoveryListener: NsdManager.DiscoveryListener? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val prefs = getSharedPreferences("gostream_prefs", Context.MODE_PRIVATE)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getLocalIpv4List" -> {
                        result.success(getLocalIpv4Addresses())
                    }
                    "setKeepScreenOn" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(true)
                    }
                    "setMulticastLock" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        toggleMulticastLock(enabled)
                        result.success(true)
                    }
                    "discoverNsd" -> {
                        val timeoutMs = (call.argument<Int>("timeoutMs") ?: 2500).toLong()
                        discoverGoStreamServices(timeoutMs) { found ->
                            result.success(found)
                        }
                    }
                    "savePref" -> {
                        val key = call.argument<String>("key") ?: ""
                        val value = call.argument<String>("value") ?: ""
                        prefs.edit().putString(key, value).apply()
                        result.success(true)
                    }
                    "loadPref" -> {
                        val key = call.argument<String>("key") ?: ""
                        result.success(prefs.getString(key, null))
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun getLocalIpv4Addresses(): List<String> {
        val list = mutableListOf<String>()
        try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            val activeNetwork = cm?.activeNetwork
            val linkProps = if (activeNetwork != null) cm.getLinkProperties(activeNetwork) else null
            linkProps?.linkAddresses?.forEach { linkAddr ->
                val addr = linkAddr.address
                if (addr is Inet4Address && !addr.isLoopbackAddress) {
                    addr.hostAddress?.let { list.add(it) }
                }
            }
        } catch (_: Exception) {
        }
        return list.distinct()
    }

    private fun toggleMulticastLock(enable: Boolean) {
        try {
            val wm = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager ?: return
            if (enable) {
                if (multicastLock == null) {
                    multicastLock = wm.createMulticastLock("gostream_mdns_tally_lock").apply {
                        setReferenceCounted(false)
                    }
                }
                if (multicastLock?.isHeld == false) {
                    multicastLock?.acquire()
                }
            } else {
                if (multicastLock?.isHeld == true) {
                    multicastLock?.release()
                }
            }
        } catch (_: Exception) {
        }
    }

    private fun discoverGoStreamServices(timeoutMs: Long, onDone: (List<Map<String, Any>>) -> Unit) {
        stopNsdDiscovery()
        toggleMulticastLock(true)

        val manager = getSystemService(Context.NSD_SERVICE) as? NsdManager
        if (manager == null) {
            onDone(emptyList())
            return
        }
        nsdManager = manager
        val foundDevices = ConcurrentHashMap<String, Map<String, Any>>()

        val listener = object : NsdManager.DiscoveryListener {
            override fun onDiscoveryStarted(regType: String) {}
            override fun onServiceLost(service: NsdServiceInfo) {}
            override fun onDiscoveryStopped(serviceType: String) {}
            override fun onStartDiscoveryFailed(serviceType: String, errorCode: Int) {
                stopNsdDiscovery()
            }
            override fun onStopDiscoveryFailed(serviceType: String, errorCode: Int) {
                stopNsdDiscovery()
            }
            override fun onServiceFound(service: NsdServiceInfo) {
                try {
                    manager.resolveService(service, object : NsdManager.ResolveListener {
                        override fun onResolveFailed(serviceInfo: NsdServiceInfo, errorCode: Int) {}
                        override fun onServiceResolved(resolvedInfo: NsdServiceInfo) {
                            val host = resolvedInfo.host?.hostAddress ?: return
                            val port = if (resolvedInfo.port > 0) resolvedInfo.port else 19010
                            val name = resolvedInfo.serviceName ?: "OSEE GoStream Deck"
                            foundDevices["$host:$port"] = mapOf(
                                "name" to name,
                                "address" to host,
                                "port" to port,
                                "source" to "mDNS (_oseectrl._tcp)"
                            )
                        }
                    })
                } catch (_: Exception) {
                }
            }
        }

        discoveryListener = listener
        try {
            manager.discoverServices("_oseectrl._tcp.", NsdManager.PROTOCOL_DNS_SD, listener)
        } catch (_: Exception) {
            onDone(emptyList())
            return
        }

        mainHandler.postDelayed({
            stopNsdDiscovery()
            onDone(foundDevices.values.toList())
        }, timeoutMs)
    }

    private fun stopNsdDiscovery() {
        val listener = discoveryListener
        discoveryListener = null
        if (listener != null) {
            try {
                nsdManager?.stopServiceDiscovery(listener)
            } catch (_: Exception) {
            }
        }
    }

    override fun onDestroy() {
        stopNsdDiscovery()
        toggleMulticastLock(false)
        super.onDestroy()
    }
}
