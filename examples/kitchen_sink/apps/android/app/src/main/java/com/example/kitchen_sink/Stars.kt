package com.example.kitchen_sink

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable

@Composable
fun Stars(rating: Long) {
    Text("★".repeat(rating.toInt().coerceIn(0, 5)), color = MaterialTheme.colorScheme.primary)
}
