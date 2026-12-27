package com.takigokul.job_radar

import android.accounts.Account
import android.accounts.AccountManager
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import com.google.android.gms.auth.api.identity.AuthorizationRequest
import com.google.android.gms.auth.api.identity.ClearTokenRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.Scope
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var waiting: MethodChannel.Result? = null
    private var tapped: String? = null

    override fun onCreate(state: android.os.Bundle?) {
        // Opening from the recent apps list repeats the old intent; that is not a tap.
        if (state == null && intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) tapped = intent.getStringExtra("open")
        super.onCreate(state)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.getStringExtra("open")?.let { tapped = it }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "job_radar/install").setMethodCallHandler { call, result ->
            if (call.method == "pickAccount") return@setMethodCallHandler pickAccount(result)
            if (call.method == "gmailToken") return@setMethodCallHandler gmailToken(call.arguments()!!, result)
            if (call.method == "mail") return@setMethodCallHandler mail(call.arguments(), result)
            if (call.method == "front") {
                // Closes the browser tab that sits on top of the app.
                startActivity(Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP))
                return@setMethodCallHandler result.success(true)
            }
            if (call.method == "tappedWidget") return@setMethodCallHandler result.success(tapped.also { tapped = null })
            if (call.method == "widgets") {
                JobWidget.redraw(this)
                return@setMethodCallHandler result.success(true)
            }
            if (call.method == "pinWidget") {
                val m = getSystemService(AppWidgetManager::class.java)
                val kind = JobWidget.all[call.argument<String>("id")]!!
                val ok = Build.VERSION.SDK_INT >= 26 && m.isRequestPinAppWidgetSupported
                if (ok) kind.getDeclaredConstructor().newInstance().preview(this)
                return@setMethodCallHandler result.success(ok && m.requestPinAppWidget(ComponentName(this, kind), null, null))
            }
            // Puts text in another app's message box. The user sends it there.
            if (call.method == "share") return@setMethodCallHandler try {
                startActivity(Intent(Intent.ACTION_SEND).setType("text/plain").setPackage(call.argument<String>("package"))
                    .putExtra(Intent.EXTRA_TEXT, call.argument<String>("text")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                result.success(true)
            } catch (e: Exception) {
                result.success(false)
            }
            if (call.method == "view") return@setMethodCallHandler try {
                val pdf = FileProvider.getUriForFile(this, "$packageName.updates", File(call.argument<String>("path")!!))
                startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(pdf, "application/pdf").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
                result.success(true)
            } catch (e: Exception) {
                result.error("view", "No app here can open PDFs. Use Save PDF instead.", null)
            }
            if (call.method != "install") return@setMethodCallHandler result.notImplemented()
            try {
                if (Build.VERSION.SDK_INT >= 26 && !packageManager.canRequestPackageInstalls()) {
                    if (call.argument<Boolean>("quiet") != true) startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")))
                    return@setMethodCallHandler result.success(false)
                }
                val uri = FileProvider.getUriForFile(this, "$packageName.updates", File(call.argument<String>("path")!!))
                startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, "application/vnd.android.package-archive")
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
                result.success(true)
            } catch (e: Exception) {
                result.error("install", e.message, null)
            }
        }
    }

    private fun pickAccount(result: MethodChannel.Result) {
        if (waiting != null) return result.error("busy", "Google's screen is already open", null)
        waiting = result
        val i = AccountManager.newChooseAccountIntent(null, null, arrayOf("com.google"), null, null, null, null)
        try {
            startActivityForResult(i, PICK)
        } catch (e: Exception) {
            waiting = null
            result.error("pick", e.message, null)
        }
    }

    /** Read-only Gmail access through Google Play services. Null means the user has to be asked, or said no. */
    private fun gmailToken(args: Map<String, Any?>, result: MethodChannel.Result) {
        val client = Identity.getAuthorizationClient(this)
        val request = AuthorizationRequest.builder()
            .setRequestedScopes(listOf(Scope("https://www.googleapis.com/auth/gmail.readonly")))
            .setAccount(Account(args["email"] as String, "com.google")).build()
        val fail = { e: Exception -> result.error("google", e.message, null) }
        fun ask() {
            client.authorize(request).addOnFailureListener(fail).addOnSuccessListener { r ->
                val screen = r.pendingIntent
                if (!r.hasResolution() || screen == null) return@addOnSuccessListener result.success(r.accessToken)
                if (args["ask"] != true) return@addOnSuccessListener result.success(null)
                if (waiting != null) return@addOnSuccessListener result.error("busy", "Google's screen is already open", null)
                waiting = result
                try {
                    startIntentSenderForResult(screen.intentSender, ALLOW, null, 0, 0, 0)
                } catch (e: Exception) {
                    waiting = null
                    fail(e)
                }
            }
        }
        val old = args["expired"] as String?
        if (old == null) ask()
        else client.clearToken(ClearTokenRequest.builder().setToken(old).build()).addOnCompleteListener { ask() }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK && requestCode != ALLOW) return super.onActivityResult(requestCode, resultCode, data)
        val result = waiting ?: return
        waiting = null
        try {
            if (requestCode == PICK) result.success(data?.getStringExtra(AccountManager.KEY_ACCOUNT_NAME))
            else if (data == null) result.success(null)
            else result.success(Identity.getAuthorizationClient(this).getAuthorizationResultFromIntent(data).accessToken)
        } catch (e: ApiException) {
            // 16 is "cancelled"
            if (e.statusCode == 16) result.success(null) else result.error("google", e.message, null)
        }
    }

    private companion object {
        const val PICK = 7001
        const val ALLOW = 7002
    }

    /** Opens a new message with the files attached, in Gmail when it is installed. The user sends it. */
    private fun mail(args: Map<String, Any>?, result: MethodChannel.Result) {
        try {
            val files = ArrayList((args!!["files"] as List<*>).map { FileProvider.getUriForFile(this, "$packageName.updates", File(it as String)) })
            val to = args["to"] as String
            val from = args["from"] as? String ?: ""
            val intent = (if (files.isEmpty()) Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:")) else Intent(Intent.ACTION_SEND_MULTIPLE).setType(if (files.all { it.path!!.endsWith(".pdf", true) }) "application/pdf" else "*/*"))
                .putExtra(Intent.EXTRA_SUBJECT, args["subject"] as String)
                .putExtra(Intent.EXTRA_TEXT, args["body"] as String)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            if (files.isNotEmpty()) intent.putParcelableArrayListExtra(Intent.EXTRA_STREAM, files)
            if (to.isNotEmpty()) intent.putExtra(Intent.EXTRA_EMAIL, arrayOf(to))
            // Gmail starts the message from this account when it is signed in on the phone.
            if (from.isNotEmpty()) intent.putExtra("fromAccountString", from)
            try {
                startActivity(Intent(intent).setPackage("com.google.android.gm"))
            } catch (e: android.content.ActivityNotFoundException) {
                startActivity(Intent.createChooser(intent, null))
            }
            result.success(true)
        } catch (e: Exception) {
            result.error("mail", e.message, null)
        }
    }
}
