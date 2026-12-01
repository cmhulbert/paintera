package org.janelia.saalfeldlab.paintera

import atlantafx.base.theme.Dracula
import atlantafx.base.theme.Theme

class PainteraTheme private constructor(
	private val themeName: String,
	private val base: Theme,
	private val palettePath: String
) : Theme {

	private val stylesheet by lazy {
		val baseCss = readResource(base::class.java, base.userAgentStylesheet)
		val paletteCss = readResource(PainteraTheme::class.java, palettePath)
		DynamicCssProperty.getDataUri("$baseCss\n$paletteCss")
	}

	override fun getName() = themeName

	override fun getUserAgentStylesheet(): String = stylesheet

	override fun getUserAgentStylesheetBSS(): String? = null

	override fun isDarkMode() = base.isDarkMode

	override fun toString() = themeName

	companion object {

		@JvmField
		val DARK: Theme = PainteraTheme("Paintera Dark", Dracula(), "/style/theme/paintera-dark.css")

		private fun readResource(anchor: Class<*>, path: String): String {
			val stream = anchor.getResourceAsStream(path) ?: error("Theme stylesheet not found: $path")
			return stream.bufferedReader().use { it.readText() }
		}
	}
}
