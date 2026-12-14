package com.example.myflutter

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.telephony.SmsManager
import android.view.Gravity
import android.view.ViewGroup
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast

class SmsComposeActivity : Activity() {
    private lateinit var recipient: EditText
    private lateinit var message: EditText
    private var pendingSend = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        recipient = EditText(this).apply {
            hint = "收件人"
            setText(intent?.data?.schemeSpecificPart?.substringBefore('?')?.trim().orEmpty())
            setSingleLine()
        }
        message = EditText(this).apply {
            hint = "短信内容"
            setText(intent?.getStringExtra(Intent.EXTRA_TEXT).orEmpty())
            minLines = 3
            gravity = Gravity.TOP
        }
        val send = Button(this).apply {
            text = "发送"
            setOnClickListener { sendMessage() }
        }
        val cancel = Button(this).apply {
            text = "取消"
            setOnClickListener { finish() }
        }
        val buttons = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.END
            addView(cancel)
            addView(send)
        }
        val density = resources.displayMetrics.density
        val padding = (24 * density).toInt()
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(padding, padding, padding, padding)
            addView(
                TextView(this@SmsComposeActivity).apply {
                    text = "发送短信"
                    textSize = 18f
                    setPadding(0, 0, 0, padding / 2)
                },
            )
            addView(recipient, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
            addView(message, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
            addView(buttons, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        }
        setContentView(root)
    }

    private fun sendMessage() {
        val target = recipient.text.toString().trim()
        val text = message.text.toString()
        if (target.isEmpty() || text.isEmpty()) {
            Toast.makeText(this, "请填写收件人和短信内容", Toast.LENGTH_SHORT).show()
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
            checkSelfPermission(Manifest.permission.SEND_SMS) != PackageManager.PERMISSION_GRANTED
        ) {
            pendingSend = true
            requestPermissions(arrayOf(Manifest.permission.SEND_SMS), SEND_PERMISSION)
            return
        }
        deliver(target, text)
    }

    private fun deliver(target: String, text: String) {
        try {
            val manager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                getSystemService(SmsManager::class.java)
            } else {
                @Suppress("DEPRECATION")
                SmsManager.getDefault()
            }
            val parts = manager.divideMessage(text)
            if (parts.size > 1) {
                manager.sendMultipartTextMessage(target, null, parts, null, null)
            } else {
                manager.sendTextMessage(target, null, text, null, null)
            }
            Toast.makeText(this, "已发送", Toast.LENGTH_SHORT).show()
            finish()
        } catch (error: Exception) {
            Toast.makeText(this, "发送失败：${error.message}", Toast.LENGTH_SHORT).show()
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == SEND_PERMISSION && pendingSend) {
            pendingSend = false
            if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
                sendMessage()
            } else {
                Toast.makeText(this, "没有短信发送权限", Toast.LENGTH_SHORT).show()
            }
        }
    }

    private companion object {
        const val SEND_PERMISSION = 60
    }
}
