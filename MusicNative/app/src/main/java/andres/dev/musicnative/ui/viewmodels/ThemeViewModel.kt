package andres.dev.musicnative.ui.viewmodels

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import andres.dev.musicnative.utils.ThemePreferences
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

data class ThemeState(
    val isDarkMode: Boolean = true,
    val primaryColor: String = "#00C6FF",
    val secondaryColor: String = "#0F0F1A"
)

class ThemeViewModel(private val repository: ThemePreferences) : ViewModel() {

    // Combinamos todos los Flows de settings en un solo ThemeState Global
    val themeState: StateFlow<ThemeState> = combine(
        repository.isDarkMode,
        repository.primaryColor,
        repository.secondaryColor
    ) { isDark, primary, secondary ->
        ThemeState(isDark, primary, secondary)
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5000),
        initialValue = ThemeState()
    )

    fun toggleDarkMode(enabled: Boolean) {
        viewModelScope.launch {
            repository.saveDarkMode(enabled)
        }
    }

    fun changePrimaryColor(colorHex: String) {
        viewModelScope.launch {
            repository.savePrimaryColor(colorHex)
        }
    }
}

// Factory custom porque el ViewModel depende de un helper (ThemePreferences)
class ThemeViewModelFactory(private val repository: ThemePreferences) : ViewModelProvider.Factory {
    override fun <T : ViewModel> create(modelClass: Class<T>): T {
        if (modelClass.isAssignableFrom(ThemeViewModel::class.java)) {
            @Suppress("UNCHECKED_CAST")
            return ThemeViewModel(repository) as T
        }
        throw IllegalArgumentException("Unknown ViewModel class")
    }
}
