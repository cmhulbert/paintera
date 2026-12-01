@file:Suppress("DEPRECATION")

package org.janelia.saalfeldlab.paintera.ui

import com.sun.javafx.PreviewFeature
import com.sun.javafx.application.PlatformImpl
import javafx.application.ConditionalFeature
import javafx.application.Platform
import javafx.geometry.Pos
import javafx.scene.Node
import javafx.scene.control.Label
import javafx.scene.layout.HBox
import javafx.scene.layout.HeaderBar
import javafx.scene.layout.HeaderDragType
import javafx.scene.paint.Color
import javafx.stage.Stage
import javafx.util.Subscription
import org.janelia.saalfeldlab.paintera.Paintera

internal class PainteraHeaderBar {

	val leading = HBox().apply {
		alignment = Pos.CENTER_LEFT
		isFillHeight = false
		isPickOnBounds = false
		styleClass += "header-bar-leading"
	}

	private val title = Label().apply {
		minWidth = 0.0
		styleClass += "header-bar-title"
	}

	private val sceneFill = Paintera.themeProperty.map { if (it.isDarkMode) Color.BLACK else Color.WHITE }

	val node = HeaderBar().apply {
		styleClass += "paintera-header-bar"
		leading = this@PainteraHeaderBar.leading
		center = title
		HeaderBar.setDragType(this@PainteraHeaderBar.leading, HeaderDragType.DRAGGABLE)
		HeaderBar.setDragType(title, HeaderDragType.DRAGGABLE)
		title.textProperty().bind(sceneProperty().flatMap { it.windowProperty() }.flatMap { (it as? Stage)?.titleProperty() })
		sceneProperty().subscribe { old, new ->
			old?.fillProperty()?.unbind()
			new?.fillProperty()?.bind(sceneFill)
		}
	}

	fun setMenuBar(menuBar: Node?): Subscription {
		menuBar ?: return Subscription.EMPTY
		leading.children += menuBar
		return Subscription { leading.children -= menuBar }
	}

	companion object {

		val isSupported : Boolean by lazy {
			when {
				runCatching { PreviewFeature.HEADER_BAR.checkEnabled() }.isFailure -> false
				else -> isExtendedWindowSupported()
			}
		}

		private fun isExtendedWindowSupported(): Boolean {
			val check = { Platform.isSupported(ConditionalFeature.EXTENDED_WINDOW) }
			if (Platform.isFxApplicationThread()) return check()
			var supported = false
			PlatformImpl.runAndWait { supported = check() }
			return supported
		}
	}
}
