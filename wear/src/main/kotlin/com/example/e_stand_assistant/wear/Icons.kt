// Несколько значков: ради них не тянуть библиотеку иконок.
package com.example.e_stand_assistant.wear

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.unit.dp

private fun icon(path: String) = ImageVector.Builder("icon", 24.dp, 24.dp, 24f, 24f)
    .addPath(PathParser().parsePathString(path).toNodes(), fill = SolidColor(Color.White))
    .build()

val PlayIcon = icon("M8,5.5v13a1,1 0 0,0 1.5,0.86l10.2,-6.5a1,1 0 0,0 0,-1.72L9.5,4.64A1,1 0 0,0 8,5.5z")
val PencilIcon = icon("M3,17.25V21h3.75L17.8,9.94l-3.75,-3.75L3,17.25zM20.7,7.04a1,1 0 0,0 0,-1.41l-2.34,-2.34a1,1 0 0,0 -1.41,0l-1.83,1.83 3.75,3.75 1.83,-1.83z")
val CheckIcon = icon("M9,16.17L4.83,12l-1.42,1.41L9,19 21,7l-1.41,-1.41z")
val CloseIcon = icon("M19,6.41L17.59,5 12,10.59 6.41,5 5,6.41 10.59,12 5,17.59 6.41,19 12,13.41 17.59,19 19,17.59 13.41,12z")
