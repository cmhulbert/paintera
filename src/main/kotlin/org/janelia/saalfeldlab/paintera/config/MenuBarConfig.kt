package org.janelia.saalfeldlab.paintera.config

import javafx.beans.property.SimpleBooleanProperty
import javafx.beans.property.SimpleObjectProperty
import org.janelia.saalfeldlab.fx.extensions.nonnull
import org.janelia.saalfeldlab.paintera.ui.PainteraHeaderBar

class MenuBarConfig {

	val isVisibleProperty = SimpleBooleanProperty(true)
	var isVisible: Boolean by isVisibleProperty.nonnull()

	val modeProperty = SimpleObjectProperty<Mode>(Mode.Default)
	var mode: Mode by modeProperty.nonnull()

	fun toggleIsVisible() {
		isVisible = !isVisible
	}

	fun cycleModes() {
		mode = mode.next()
	}

	enum class Mode {
		OVERLAY,
		TOP,
		HEADER;

		fun next(): Mode {
			val modes = available()
			return modes[(modes.indexOf(this) + 1) % modes.size]
		}

		companion object {
			val Default: Mode
				get() = if (PainteraHeaderBar.isSupported) HEADER else OVERLAY

			fun available() = entries.filter { it != HEADER || PainteraHeaderBar.isSupported }
		}
	}

	companion object {
		private data class Config( val isVisible: Boolean = true, val mode: Mode = Mode.Default)

		fun MenuBarConfig.isDefault() = Config(isVisible, mode) == Config()
	}
}
