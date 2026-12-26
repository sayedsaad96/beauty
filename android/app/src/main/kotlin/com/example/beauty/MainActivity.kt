package com.example.beauty

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  private var pendingPermissionResult: MethodChannel.Result? = null
  private var openedSink: EventChannel.EventSink? = null

  companion object {
    private const val PUSH_METHOD_CHANNEL = "beauty/push"
    private const val PUSH_TOKEN_CHANNEL = "beauty/push/token"
    private const val PUSH_OPENED_CHANNEL = "beauty/push/opened"
    private const val REQ_POST_NOTIFICATIONS = 4201
    private val EXTRA_KEYS = listOf(
      "notification_id",
      "target_type",
      "target_id",
      "recipient_user_id",
      "route",
    )

    @Volatile
    private var tokenSink: EventChannel.EventSink? = null

    /** Called by the FirebaseMessagingService implementation once Firebase is configured. */
    @JvmStatic
    fun emitTokenRefresh(token: String) {
      if (token.isNotBlank()) {
        tokenSink?.success(token)
      }
    }
  }

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    val messenger = flutterEngine.dartExecutor.binaryMessenger

    MethodChannel(messenger, PUSH_METHOD_CHANNEL).setMethodCallHandler { call, result ->
      when (call.method) {
        "requestPermission" -> handleRequestPermission(result)
        "getToken" -> handleGetToken(result)
        "getInitialMessage" -> result.success(extractPushPayload(intent, clearExtras = true))
        else -> result.notImplemented()
      }
    }

    EventChannel(messenger, PUSH_TOKEN_CHANNEL).setStreamHandler(
      object : EventChannel.StreamHandler {
        override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
          tokenSink = events
        }

        override fun onCancel(arguments: Any?) {
          tokenSink = null
        }
      },
    )

    EventChannel(messenger, PUSH_OPENED_CHANNEL).setStreamHandler(
      object : EventChannel.StreamHandler {
        override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
          openedSink = events
        }

        override fun onCancel(arguments: Any?) {
          openedSink = null
        }
      },
    )
  }

  override fun onNewIntent(intent: Intent) {
    super.onNewIntent(intent)
    setIntent(intent)
    val payload = extractPushPayload(intent, clearExtras = true)
    if (payload != null) {
      openedSink?.success(payload)
    }
  }

  private fun handleRequestPermission(result: MethodChannel.Result) {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
      result.success(true)
      return
    }
    val granted = ContextCompat.checkSelfPermission(
      this,
      Manifest.permission.POST_NOTIFICATIONS,
    ) == PackageManager.PERMISSION_GRANTED
    if (granted) {
      result.success(true)
      return
    }
    if (pendingPermissionResult != null) {
      result.success(false)
      return
    }
    pendingPermissionResult = result
    ActivityCompat.requestPermissions(
      this,
      arrayOf(Manifest.permission.POST_NOTIFICATIONS),
      REQ_POST_NOTIFICATIONS,
    )
  }

  override fun onRequestPermissionsResult(
    requestCode: Int,
    permissions: Array<out String>,
    grantResults: IntArray,
  ) {
    super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    if (requestCode == REQ_POST_NOTIFICATIONS) {
      val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
      pendingPermissionResult?.success(granted)
      pendingPermissionResult = null
    }
  }

  private fun handleGetToken(result: MethodChannel.Result) {
    // Reflection avoids hard compile dependency on Firebase until google-services.json (OD-06)
    // is provisioned, while immediately working once firebase-messaging is added.
    try {
      val firebaseAppClass = Class.forName("com.google.firebase.FirebaseApp")
      val apps = firebaseAppClass.getMethod("getApps", android.content.Context::class.java)
        .invoke(null, this) as? List<*>
      if (apps.isNullOrEmpty()) {
        result.success(null)
        return
      }
      val messagingClass = Class.forName("com.google.firebase.messaging.FirebaseMessaging")
      val instance = messagingClass.getMethod("getInstance").invoke(null)
      val task = messagingClass.getMethod("getToken").invoke(instance)
      val taskClass = Class.forName("com.google.android.gms.tasks.Task")
      val isComplete = taskClass.getMethod("isComplete").invoke(task) as Boolean
      if (isComplete) {
        val isSuccessful = taskClass.getMethod("isSuccessful").invoke(task) as Boolean
        result.success(if (isSuccessful) taskClass.getMethod("getResult").invoke(task) as? String else null)
        return
      }
      val listenerClass = Class.forName("com.google.android.gms.tasks.OnCompleteListener")
      val proxy = java.lang.reflect.Proxy.newProxyInstance(
        listenerClass.classLoader,
        arrayOf(listenerClass),
      ) { _, _, args ->
        val completed = args?.firstOrNull()
        val ok = completed != null &&
          (taskClass.getMethod("isSuccessful").invoke(completed) as? Boolean == true)
        val token = if (ok) taskClass.getMethod("getResult").invoke(completed) as? String else null
        runOnUiThread { result.success(token) }
        null
      }
      taskClass.getMethod("addOnCompleteListener", listenerClass).invoke(task, proxy)
    } catch (_: Throwable) {
      result.success(null)
    }
  }

  private fun extractPushPayload(intent: Intent?, clearExtras: Boolean): Map<String, String>? {
    val extras = intent?.extras ?: return null
    val map = mutableMapOf<String, String>()
    for (key in EXTRA_KEYS) {
      val value = extras.getString(key)
      if (!value.isNullOrBlank()) {
        map[key] = value
      }
    }
    if (map.isEmpty()) return null
    if (clearExtras) {
      for (key in EXTRA_KEYS) {
        intent.removeExtra(key)
      }
    }
    return map
  }
}
