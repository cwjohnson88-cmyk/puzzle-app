package com.puzzleapp.puzzle_app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Adds one thing Flutter's image_picker cannot do: let the player choose WHICH
 * app to pick a picture from.
 *
 * image_picker fires ACTION_GET_CONTENT without a chooser, so Android hands it
 * straight to whichever app is the default handler — on this phone that is the
 * Files browser, which is not where anybody keeps their photos. Wrapping the
 * same intent in Intent.createChooser puts the row of apps along the bottom
 * (Gallery, Photos, Files, Drive), and whichever one the player opens then
 * provides its own familiar "tap a photo, hit Add" flow.
 *
 * Reading the returned content:// URI needs no storage permission — the picker
 * grants access to that one item — so this does not weaken the app's
 * no-permissions promise.
 */
class MainActivity : FlutterActivity() {

    private companion object {
        const val CHANNEL = "puzzle_app/pick_image"
        const val REQUEST_PICK_IMAGE = 0x9101
    }

    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result -> handle(call, result) }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "pickImage") {
            result.notImplemented()
            return
        }
        if (pending != null) {
            result.error("busy", "A picker is already open", null)
            return
        }

        // The chooser is based on ACTION_PICK, which is what gallery apps
        // register for — Samsung Gallery and Google Photos on this phone — with
        // ACTION_GET_CONTENT carried along so the file browsers appear too.
        //
        // The point is that the player CHOOSES. image_picker fired
        // GET_CONTENT with no chooser, so Android sent it straight to the
        // default handler and there was no way to reach a gallery at all.
        // Basing the chooser on PICK puts the photo apps first; Files is one
        // more icon in the row rather than the only destination.
        //
        // Neither action needs a storage permission: whichever app the player
        // opens returns a single URI with read access granted to it.
        val pick = Intent(Intent.ACTION_PICK).apply { type = "image/*" }
        val getContent = Intent(Intent.ACTION_GET_CONTENT).apply {
            type = "image/*"
            addCategory(Intent.CATEGORY_OPENABLE)
        }

        val hasGalleryApp =
            packageManager.queryIntentActivities(pick, 0).isNotEmpty()
        val base = if (hasGalleryApp) pick else getContent

        val chooser = Intent.createChooser(base, "Choose a picture").apply {
            if (hasGalleryApp) {
                putExtra(Intent.EXTRA_INITIAL_INTENTS, arrayOf(getContent))
            }
        }

        pending = result
        try {
            startActivityForResult(chooser, REQUEST_PICK_IMAGE)
        } catch (e: Exception) {
            pending = null
            result.error("no_picker", e.message, null)
        }
    }

    override fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?,
    ) {
        if (requestCode != REQUEST_PICK_IMAGE) {
            // Everything else belongs to the plugins, camera capture included.
            super.onActivityResult(requestCode, resultCode, data)
            return
        }

        val result = pending ?: return
        pending = null

        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            // Backing out of the chooser is not an error, it is a decision.
            result.success(null)
            return
        }

        try {
            result.success(copyToCache(uri))
        } catch (e: Exception) {
            result.error("read_failed", e.message, null)
        }
    }

    /**
     * Copies the picked item into our own cache and returns the path.
     *
     * The Dart side needs a real file it can decode, and the granted URI
     * permission does not outlive this activity result.
     */
    private fun copyToCache(uri: Uri): String {
        val dir = File(cacheDir, "picked").apply { mkdirs() }
        val target = File(dir, "pick_${System.currentTimeMillis()}")
        contentResolver.openInputStream(uri).use { input ->
            requireNotNull(input) { "could not open the chosen picture" }
            target.outputStream().use { output -> input.copyTo(output) }
        }
        return target.absolutePath
    }
}
