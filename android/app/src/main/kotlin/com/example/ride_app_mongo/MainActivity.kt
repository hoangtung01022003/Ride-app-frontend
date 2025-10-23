package com.example.ride_app_mongo

import android.content.Context
import android.os.Bundle
import android.view.View
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import vn.map4d.map.core.MFMapView
import vn.map4d.map.core.Map4D
import vn.map4d.map.core.OnMapReadyCallback

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "map4d_native_view",
            MFMapViewFactory()
        )
    }
}

class MFMapViewFactory : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, id: Int, args: Any?): PlatformView {
        return Map4DNativeView(context, args as? Map<String, Any>)
    }
}

class Map4DNativeView(
    private val context: Context,
    private val creationParams: Map<String, Any>?
) : PlatformView, OnMapReadyCallback {
    
    private var mapView: MFMapView? = null
    private var map4d: Map4D? = null
    private var isDisposed = false

    init {
        try {
            mapView = MFMapView(context, null)
            mapView?.let { mv ->
                // Safer lifecycle management
                mv.onCreate(null)
                mv.onResume()
                mv.getMapAsync(this)
            }
        } catch (e: Exception) {
            println("Error initializing Map4D: ${e.message}")
        }
    }

    override fun onMapReady(map: Map4D) {
        if (isDisposed) return
        
        try {
            map4d = map
            
            // Set initial camera position safely
            val initialLat = creationParams?.get("initialLat") as? Double ?: 16.047079
            val initialLng = creationParams?.get("initialLng") as? Double ?: 108.206230
            val initialZoom = creationParams?.get("initialZoom") as? Double ?: 12.0
            
            // Basic map setup
            map.isMyLocationEnabled = true
            
            println("Map4D ready - Lat: $initialLat, Lng: $initialLng, Zoom: $initialZoom")
            
        } catch (e: Exception) {
            println("Error in onMapReady: ${e.message}")
        }
    }

    override fun getView(): View? {
        return if (!isDisposed) mapView else null
    }

    override fun dispose() {
        if (isDisposed) return
        
        isDisposed = true
        
        try {
            map4d = null
            mapView?.let { mv ->
                mv.onPause()
                mv.onDestroy()
            }
            mapView = null
        } catch (e: Exception) {
            println("Error disposing Map4D: ${e.message}")
        }
    }
}

