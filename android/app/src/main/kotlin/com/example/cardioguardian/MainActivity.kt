package com.example.cardioguardian

import android.Manifest
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
	private val CHANNEL = "com.example.cardioguardian/bonded_devices"

	override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
		super.configureFlutterEngine(flutterEngine)

		MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
			when (call.method) {
				"getBondedDevices" -> {
					try {
						val devices = getBondedDevices()
						result.success(devices)
					} catch (e: SecurityException) {
						result.error(
							"no_permission",
							"Missing BLUETOOTH_CONNECT permission",
							e.localizedMessage
						)
					} catch (e: Throwable) {
						result.error("error", e.message, e.stackTraceToString())
					}
				}
				else -> result.notImplemented()
			}
		}
	}

	private fun getBondedDevices(): List<Map<String, Any?>> {
		// On Android 12+ we must have BLUETOOTH_CONNECT permission
		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
			val granted = checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED
			if (!granted) throw SecurityException("BLUETOOTH_CONNECT not granted")
		}

		val manager = getSystemService(BLUETOOTH_SERVICE) as BluetoothManager
		val adapter: BluetoothAdapter? = manager.adapter
		val bonded = adapter?.bondedDevices ?: emptySet()
		val list = mutableListOf<Map<String, Any?>>()
		bonded.forEach { d ->
			val map = hashMapOf<String, Any?>(
				"id" to d.address, // MAC address
				"name" to (d.name ?: d.address),
				"type" to d.type,  // 1=CLASSIC, 2=LE, 3=DUAL, 0=UNKNOWN
				"bondState" to d.bondState // 10=NONE, 11=BONDING, 12=BONDED
			)
			list.add(map)
		}
		return list
	}
}
