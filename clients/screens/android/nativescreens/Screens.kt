// Shows the screens that screens.blood describes, with Material 3 in Jetpack Compose. It knows nothing about any app: which
// screens there are, what they say and what a press does is all in the Blood code. An app gives `Model.show` what
// `Screens.json` writes, and passes what `use` gets on to `Screens.used`.
package nativescreens

import android.text.format.DateFormat
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.calculateEndPadding
import androidx.compose.foundation.layout.calculateStartPadding
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LargeTopAppBar
import androidx.compose.material3.ListItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TimePicker
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.material3.rememberTimePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.SaveableStateHolder
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.autofill.ContentType
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.contentType
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import java.time.DateTimeException
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime
import java.time.temporal.ChronoUnit
import java.util.Date
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

// What `Screens.json` writes.

@Immutable
internal data class Shown(val tabs: List<Tab> = emptyList(), val stack: List<Screen> = emptyList(), val sheet: Screen? = null) {
    /// The one that can be touched.
    val top: Screen? get() = sheet ?: stack.lastOrNull()
}

internal enum class Symbol { RECORDS, PERSON, MORE }

@Immutable
internal data class Tab(val key: String, val label: String, val symbol: Symbol, val isCurrent: Boolean)

@Immutable
internal data class Screen(
    val key: String, val title: String, val notice: String, val empty: String, val close: Press?, val action: Press?,
    val canRefresh: Boolean, val canGoBack: Boolean, val isLoading: Boolean, val sections: List<Part>, val question: Question?,
    val focus: Focus?, val submit: String,
) {
    val items: List<Item> get() = sections.flatMap { it.items }
}

@Immutable
internal data class Part(val key: String, val items: List<Item>, val footer: String)

@Immutable
internal data class Question(val words: String, val answers: List<Press>)

/// A new turn asks for the same field again.
@Immutable
internal data class Focus(val key: String, val turn: Long)

internal enum class Purpose { PLAIN, ADD, CONFIRM, CANCEL, DESTRUCTIVE }

@Immutable
internal data class Press(val key: String, val label: String, val role: Purpose, val isBusy: Boolean)

internal enum class Kind { NOTE, ROW, BUTTON, VALUE, LONG_VALUE, TEXT, LINES, NUMBER, EMAIL, PASSWORD, SWITCH, TIME, CHOICE }

private val WRITTEN = setOf(Kind.TEXT, Kind.LINES, Kind.NUMBER, Kind.EMAIL, Kind.PASSWORD)

@Immutable
internal data class Option(val id: Long?, val label: String)

@Immutable
internal data class Item(
    val key: String, val label: String, val kind: Kind, val text: String, val hint: String, val on: Boolean, val number: Long?,
    val isOptional: Boolean, val options: List<Option>, val press: Press, val view: Named?,
)

/// Asks for one of the app's own views. The item's text stands in for it if the app has none of this name.
@Immutable
internal data class Named(val name: String, val values: NativeValues)

/// Android's `optString` makes "null" of a null.
private fun JSONObject.text(name: String): String = if (isNull(name)) "" else getString(name)
private fun <T> JSONArray?.list(read: (JSONObject) -> T): List<T> =
    if (this == null) emptyList() else List(length()) { read(getJSONObject(it)) }

private fun shownFrom(made: JSONObject) = Shown(
    tabs = made.optJSONArray("tabs").list {
        Tab(it.getString("key"), it.getString("label"), Symbol.valueOf(it.getString("symbol").uppercase()), it.optBoolean("is_current"))
    },
    stack = made.getJSONArray("stack").list(::screenFrom),
    sheet = made.optJSONObject("sheet")?.let(::screenFrom),
)

private fun screenFrom(made: JSONObject) = Screen(
    key = made.getString("key"), title = made.getString("title"), notice = made.text("notice"), empty = made.text("empty"),
    close = made.optJSONObject("close")?.let(::pressFrom), action = made.optJSONObject("action")?.let(::pressFrom),
    canRefresh = made.optBoolean("can_refresh"), canGoBack = made.optBoolean("can_go_back"), isLoading = made.optBoolean("is_loading"),
    sections = made.optJSONArray("sections").list { Part(it.getString("key"), it.getJSONArray("items").list(::itemFrom), it.text("footer")) },
    question = made.optJSONObject("question")?.let { Question(it.getString("words"), it.getJSONArray("answers").list(::pressFrom)) },
    focus = made.optJSONObject("focus")?.let { Focus(it.getString("key"), it.optLong("turn")) },
    submit = made.text("submit"),
)

private fun pressFrom(made: JSONObject) = Press(
    made.getString("key"), made.getString("label"), Purpose.valueOf(made.text("role").ifEmpty { "plain" }.uppercase()),
    made.optBoolean("is_busy"),
)

private fun itemFrom(made: JSONObject) = Item(
    key = made.getString("key"), label = made.getString("label"), kind = Kind.valueOf(made.getString("kind").uppercase()),
    text = made.text("text"), hint = made.text("hint"), on = made.optBoolean("on"),
    number = if (made.isNull("number")) null else made.getLong("number"), isOptional = made.optBoolean("is_optional"),
    options = made.optJSONArray("options").list { Option(it.getLong("id"), it.getString("label")) }, press = pressFrom(made),
    view = made.optJSONObject("view")?.let { Named(it.getString("name"), valuesFrom(it.getJSONObject("values"))) },
)

private fun valuesFrom(made: JSONObject) =
    NativeValues(made.keys().asSequence().associateWith { if (made.isNull(it)) null else made.get(it) })

/** What the Blood code shows now. Only the main thread uses it, and `use` has called `show` before it returns. */
class Model(val use: (key: String, value: String) -> Unit, val back: () -> Unit) {
    internal var shown by mutableStateOf(Shown())
        private set
    internal var canGoBack by mutableStateOf(false)
        private set
    internal var isRefreshing by mutableStateOf(false)
        private set
    /// The Blood code only tells how long a password is.
    private var password by mutableStateOf("")
    /// The screen and the field that had the focus last because the Blood code asked, so that coming back doesn't take it again.
    private var focused: Pair<String, Focus>? = null
    private var last: String? = null

    fun show(json: String, canGoBack: Boolean) {
        isRefreshing = false
        this.canGoBack = canGoBack
        if (json == last) return
        shown = try {
            shownFrom(JSONObject(json))
        } catch (e: JSONException) {
            throw IllegalStateException("screens.blood and Screens.kt differ", e)
        } catch (e: IllegalArgumentException) { // a kind, a role or a symbol that isn't known here
            throw IllegalStateException("screens.blood and Screens.kt differ", e)
        }
        last = json
        if (shown.top?.items.orEmpty().none { it.kind == Kind.PASSWORD && it.text.isNotEmpty() }) password = ""
        if (shown.top?.focus == null || shown.top?.key != focused?.first) focused = null
    }

    /// Does nothing on a screen that is sliding away, because the same key may do something on the next one.
    internal fun press(screen: Screen, key: String, value: String = "") {
        if (shown.top?.key == screen.key) use(key, value)
    }

    internal fun refresh(screen: Screen) {
        if (shown.top?.key != screen.key) return
        use("refresh", "")
        isRefreshing = true // after the `show` that comes from asking. The next one ends it.
    }

    internal fun text(item: Item): String =
        if (item.kind == Kind.PASSWORD) password else shown.top?.items?.find { it.key == item.key }?.text ?: item.text

    internal fun write(screen: Screen, item: Item, text: String) {
        if (item.kind == Kind.PASSWORD) password = text
        press(screen, item.key, text)
    }

    /// Whether the field still has to get the focus.
    internal fun takeFocus(screen: Screen): Boolean {
        val asked = Pair(screen.key, screen.focus ?: return false)
        if (asked == focused) return false
        focused = asked
        return true
    }
}

private val LocalViews = staticCompositionLocalOf { emptyMap<String, NativeView>() }

/** `views` are the app's own, by the names that its Blood code has for them. `light` and `dark` are its colours. */
@Composable
fun Screens(model: Model, views: Map<String, NativeView> = emptyMap(), light: ColorScheme = LIGHT, dark: ColorScheme = DARK) {
    CompositionLocalProvider(LocalViews provides views) { Themed(model, if (isSystemInDarkTheme()) dark else light) }
}

@Composable
private fun Themed(model: Model, colors: ColorScheme) {
    MaterialTheme(colors) {
        Surface(Modifier.fillMaxSize()) {
            BackHandler(enabled = model.canGoBack) { model.back() }
            PutKeyboardAway(model.shown.top?.key)
            val pages = rememberSaveableStateHolder()
            AnimatedContent(
                targetState = model.shown.sheet?.key,
                modifier = Modifier.fillMaxSize(),
                transitionSpec = {
                    if (targetState != null) slideInVertically { it / 3 } + fadeIn() togetherWith fadeOut()
                    else fadeIn() togetherWith slideOutVertically { it / 3 } + fadeOut()
                },
                label = "sheet",
            ) { key ->
                if (key == null) Pages(model, pages)
                else Lasting(model.shown.sheet?.takeIf { it.key == key }) { ScreenView(model, it, isSheet = true) }
            }
        }
    }
}

/// When another screen comes on top. Else the keyboard can stay after a form closes, and hide the tabs. A field that a new screen
/// gives the focus to gets it a frame later.
@Composable
private fun PutKeyboardAway(top: String?) {
    val focus = LocalFocusManager.current
    val keyboard = LocalSoftwareKeyboardController.current
    val before = remember { arrayOf(top) }
    LaunchedEffect(top) {
        if (before[0] != top) {
            focus.clearFocus(force = true)
            keyboard?.hide()
        }
        before[0] = top
    }
}

/// `depth` tells whether a screen opens or closes.
private data class Place(val key: String, val depth: Int)

@Composable
private fun Pages(model: Model, kept: SaveableStateHolder) {
    val (tabs, stack) = model.shown
    val place = Place(stack.lastOrNull()?.key ?: return, stack.size)
    val keys = stack.map { it.key }
    // A screen that closed starts at the top the next time. The first of a stack stays as it was, because a tab leads back to it.
    var before by remember { mutableStateOf(keys) }
    LaunchedEffect(keys) {
        for (key in before.drop(1) - keys.toSet()) kept.removeState(key)
        before = keys
    }
    Scaffold(
        contentWindowInsets = WindowInsets(0, 0, 0, 0), // each screen takes care of its own
        bottomBar = { if (tabs.isNotEmpty()) Tabs(model, tabs) },
    ) { padding ->
        AnimatedContent(
            targetState = place,
            modifier = Modifier.fillMaxSize().padding(padding).consumeWindowInsets(padding),
            transitionSpec = {
                val way = targetState.depth.compareTo(initialState.depth) // 0 from tab to tab
                slideInHorizontally { way * it / 4 } + fadeIn() togetherWith slideOutHorizontally { -way * it / 4 } + fadeOut()
            },
            contentKey = { it.key },
            label = "page",
        ) { (key) ->
            kept.SaveableStateProvider(key) {
                Lasting(model.shown.stack.find { it.key == key }) { ScreenView(model, it, isSheet = false) }
            }
        }
    }
}

@Composable
private fun Tabs(model: Model, tabs: List<Tab>) {
    NavigationBar {
        for (tab in tabs) {
            NavigationBarItem(
                selected = tab.isCurrent,
                onClick = { if (model.shown.sheet == null) model.use(tab.key, "") },
                icon = { Icon(iconOf(tab.symbol), contentDescription = null) }, // the label says it
                label = { Text(tab.label, maxLines = 1, overflow = TextOverflow.Ellipsis) },
            )
        }
    }
}

/// Keeps showing the last screen that there was while it slides away.
@Composable
private fun Lasting(screen: Screen?, content: @Composable (Screen) -> Unit) {
    val held = remember { arrayOf(screen) }
    if (screen != null) held[0] = screen
    held[0]?.let { content(it) }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ScreenView(model: Model, screen: Screen, isSheet: Boolean) {
    val rows = rememberLazyListState() // not in the list itself, which goes away while it loads
    val collapsing = TopAppBarDefaults.exitUntilCollapsedScrollBehavior()
    var isCut by rememberSaveable(screen.title) { mutableStateOf(false) }
    val title = @Composable {
        Text(
            screen.title, Modifier.semantics { heading() }, maxLines = if (isSheet) 1 else 2, overflow = TextOverflow.Ellipsis,
            onTextLayout = { if (it.hasVisualOverflow) isCut = true },
        )
    }
    val start = @Composable {
        val close = screen.close
        if (screen.canGoBack) {
            IconButton({ model.press(screen, "back") }) { Icon(BACK, "Back") }
        } else if (close != null) {
            IconButton({ model.press(screen, close.key) }) { Icon(CLOSE, close.label) }
        }
    }
    val action = screen.action
    val floats = action?.role == Purpose.ADD
    val ends = @Composable { if (action != null && !floats) SmallButton(model, screen, action) }
    Scaffold(
        modifier = if (isSheet) Modifier else Modifier.nestedScroll(collapsing.nestedScrollConnection),
        contentWindowInsets = WindowInsets.safeDrawing, // the keyboard too
        topBar = {
            if (isSheet) {
                TopAppBar(title = title, navigationIcon = start, actions = { ends() })
            } else {
                LargeTopAppBar(title = title, navigationIcon = start, actions = { ends() }, scrollBehavior = collapsing)
            }
        },
        floatingActionButton = {
            if (action != null && floats) {
                FloatingActionButton({ if (!action.isBusy) model.press(screen, action.key) }) {
                    if (action.isBusy) Busy(action.label) else Icon(PLUS, action.label)
                }
            }
        },
    ) { padding ->
        val direction = LocalLayoutDirection.current
        val sides = PaddingValues(
            start = padding.calculateStartPadding(direction), top = padding.calculateTopPadding(),
            end = padding.calculateEndPadding(direction),
        )
        // The rows scroll behind the system's bar at the bottom, and the last one can get above the floating button.
        val end = padding.calculateBottomPadding() + if (floats) 88.dp else 16.dp
        Column(Modifier.fillMaxSize().padding(sides).consumeWindowInsets(padding)) {
            if (screen.notice.isNotEmpty()) Notice(screen.notice)
            if (screen.canRefresh) {
                PullToRefreshBox(model.isRefreshing, { model.refresh(screen) }, Modifier.fillMaxSize()) {
                    Content(model, screen, rows, end, isCut)
                }
            } else {
                Content(model, screen, rows, end, isCut)
            }
        }
    }
    screen.question?.let { Asking(model, screen, it) }
}

@Composable
private fun Content(model: Model, screen: Screen, rows: LazyListState, end: Dp, showsTitle: Boolean) {
    val written = screen.items.filter { it.kind in WRITTEN }.map { it.key }
    val requesters = remember(written) { written.associateWith { FocusRequester() } }
    val show = @Composable { item: Item ->
        ItemView(model, screen, item, requesters[item.key], requesters[written.getOrNull(written.indexOf(item.key) + 1)])
    }
    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
        val width = Modifier.widthIn(max = 640.dp).fillMaxSize()
        if (screen.items.any { it.kind == Kind.ROW }) {
            LazyColumn(width, rows, PaddingValues(bottom = end)) {
                screen.sections.forEachIndexed { i, part ->
                    if (i > 0) item("line-${part.key}") { HorizontalDivider(Modifier.padding(16.dp, 8.dp)) }
                    items(part.items, key = { it.key }) { show(it) }
                    if (part.footer.isNotEmpty()) item("footer-${part.key}") { Footer(part.footer) }
                }
            }
        } else {
            // All fields exist, so that the keyboard can go to the next one and a field that isn't in sight can get the focus.
            val isEmpty = screen.sections.isEmpty()
            val way = if (isEmpty) Arrangement.Center else Arrangement.Top
            Column(width.verticalScroll(rememberScrollState()).padding(bottom = end), way) {
                if (showsTitle) Text(screen.title, Modifier.padding(16.dp, 8.dp), style = MaterialTheme.typography.titleLarge)
                if (isEmpty && !screen.isLoading && screen.empty.isNotEmpty()) {
                    Text(screen.empty, Modifier.fillMaxWidth().padding(32.dp), quiet(), textAlign = TextAlign.Center)
                }
                screen.sections.forEachIndexed { i, part ->
                    if (i > 0) Spacer(Modifier.height(16.dp))
                    for (item in part.items) key(item.key) { show(item) }
                    if (part.footer.isNotEmpty()) Footer(part.footer)
                }
            }
        }
        if (screen.isLoading && !model.isRefreshing) Box(Modifier.align(Alignment.Center)) { Busy("Loading") }
    }
}

@Composable
private fun quiet() = MaterialTheme.colorScheme.onSurfaceVariant

@Composable
private fun Footer(words: String) = Text(words, Modifier.padding(16.dp, 8.dp), quiet(), style = MaterialTheme.typography.bodySmall)

@Composable
private fun Notice(words: String) {
    Surface(
        Modifier.fillMaxWidth().padding(16.dp, 8.dp).semantics { liveRegion = LiveRegionMode.Polite },
        shape = MaterialTheme.shapes.medium, color = MaterialTheme.colorScheme.errorContainer,
    ) { Text(words, Modifier.padding(16.dp, 12.dp), style = MaterialTheme.typography.bodyMedium) }
}

@Composable
private fun Busy(label: String) {
    Box(Modifier.size(48.dp), contentAlignment = Alignment.Center) {
        CircularProgressIndicator(Modifier.size(24.dp).semantics { contentDescription = label }, strokeWidth = 2.dp)
    }
}

/// For the top of a screen and for questions.
@Composable
private fun SmallButton(model: Model, screen: Screen, press: Press) {
    if (press.isBusy) return Busy(press.label)
    val colour = if (press.role == Purpose.DESTRUCTIVE) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.primary
    TextButton({ model.press(screen, press.key) }, colors = ButtonDefaults.textButtonColors(contentColor = colour)) { Text(press.label) }
}

@Composable
private fun Asking(model: Model, screen: Screen, question: Question) {
    val (cancels, others) = question.answers.partition { it.role == Purpose.CANCEL }
    AlertDialog(
        onDismissRequest = { cancels.firstOrNull()?.let { model.press(screen, it.key) } }, // an answer closes it
        text = { Text(question.words, style = MaterialTheme.typography.bodyLarge) },
        dismissButton = { for (answer in cancels) SmallButton(model, screen, answer) },
        confirmButton = { for (answer in others) SmallButton(model, screen, answer) },
    )
}

/// `requester` gives a field that is written in the focus, and `next` is the one that the keyboard goes to from there.
@Composable
private fun ItemView(model: Model, screen: Screen, item: Item, requester: FocusRequester?, next: FocusRequester?) {
    val place = remember { BringIntoViewRequester() }
    LaunchedEffect(screen.focus) {
        if (screen.focus?.key != item.key) return@LaunchedEffect
        withFrameNanos {} // a new screen has no places yet to scroll to
        if (model.takeFocus(screen)) {
            requester?.requestFocus()
            place.bringIntoView()
        }
    }
    val inset = Modifier.bringIntoViewRequester(place).fillMaxWidth().padding(16.dp, 8.dp)
    when (item.kind) {
        Kind.NOTE -> Text(item.label, inset, quiet())
        Kind.ROW -> ListItem(
            headlineContent = { Text(item.label) },
            supportingContent = if (item.text.isEmpty()) null else { { Text(item.text) } },
            modifier = Modifier.bringIntoViewRequester(place).clickable(role = Role.Button) { model.press(screen, item.key) },
        )
        Kind.BUTTON -> WideButton(model, screen, item.press, inset)
        Kind.VALUE, Kind.LONG_VALUE -> Value(item, inset)
        Kind.TEXT, Kind.LINES, Kind.NUMBER, Kind.EMAIL, Kind.PASSWORD ->
            Field(model, screen, item, if (requester == null) inset else inset.focusRequester(requester), next)
        Kind.SWITCH -> Row(
            Modifier.bringIntoViewRequester(place).fillMaxWidth()
                .toggleable(item.on, role = Role.Switch) { model.press(screen, item.key, if (it) "1" else "0") }
                .heightIn(min = 56.dp).padding(16.dp, 8.dp),
            Arrangement.spacedBy(16.dp), Alignment.CenterVertically,
        ) {
            Text(item.label, Modifier.weight(1f))
            Switch(item.on, onCheckedChange = null) // the row does it
        }
        Kind.TIME -> Time(model, screen, item, inset)
        Kind.CHOICE -> Choice(model, screen, item, inset)
    }
}

@Composable
private fun Value(item: Item, modifier: Modifier) {
    val label = @Composable { more: Modifier ->
        if (item.label.isNotEmpty()) Text(item.label, more, quiet(), style = MaterialTheme.typography.labelMedium)
    }
    val own = LocalViews.current[item.view?.name]
    if (item.view == null || own == null) {
        Column(modifier.semantics(mergeDescendants = true) {}) {
            label(Modifier)
            SelectionContainer { Text(item.text.ifEmpty { "–" }) }
        }
    } else {
        Column(modifier, Arrangement.spacedBy(4.dp)) {
            label(Modifier.semantics { heading() })
            own(item.view.values)
        }
    }
}

@Composable
private fun WideButton(model: Model, screen: Screen, press: Press, modifier: Modifier) {
    val use = { model.press(screen, press.key) }
    val label = @Composable { if (press.isBusy) Busy(press.label) else Text(press.label) }
    when (press.role) {
        Purpose.CONFIRM -> Button(use, modifier.heightIn(min = 48.dp), enabled = !press.isBusy) { label() }
        Purpose.DESTRUCTIVE -> OutlinedButton(
            use, modifier.heightIn(min = 48.dp), enabled = !press.isBusy,
            colors = ButtonDefaults.outlinedButtonColors(contentColor = MaterialTheme.colorScheme.error),
        ) { label() }
        Purpose.PLAIN, Purpose.ADD, Purpose.CANCEL -> TextButton(use, modifier.heightIn(min = 48.dp), enabled = !press.isBusy) { label() }
    }
}

@Composable
private fun Field(model: Model, screen: Screen, item: Item, modifier: Modifier, next: FocusRequester?) {
    val text = model.text(item)
    // The Blood code has the text, and this has the caret and what the keyboard is still composing.
    var held by remember { mutableStateOf(TextFieldValue(text, TextRange(text.length))) }
    val value = if (held.text == text) held else TextFieldValue(text, TextRange(text.length))
    val submits = next == null && screen.submit.isNotEmpty()
    val keyboard = LocalSoftwareKeyboardController.current
    OutlinedTextField(
        value = value,
        onValueChange = {
            held = it
            if (it.text != model.text(item)) model.write(screen, item, it.text)
        },
        modifier = when (item.kind) {
            Kind.EMAIL -> modifier.semantics { contentType = ContentType.Username } // what goes with the password
            Kind.PASSWORD -> modifier.semantics { contentType = ContentType.Password }
            else -> modifier
        },
        label = { Text(item.label) },
        placeholder = if (item.hint.isEmpty()) null else { { Text(item.hint) } },
        visualTransformation = if (item.kind == Kind.PASSWORD) PasswordVisualTransformation() else VisualTransformation.None,
        keyboardOptions = KeyboardOptions(
            capitalization =
                if (item.kind == Kind.TEXT || item.kind == Kind.LINES) KeyboardCapitalization.Sentences else KeyboardCapitalization.None,
            autoCorrectEnabled = if (item.kind == Kind.EMAIL || item.kind == Kind.PASSWORD) false else null,
            keyboardType = when (item.kind) {
                Kind.NUMBER -> KeyboardType.Phone // the one for numbers has no minus sign on every phone
                Kind.EMAIL -> KeyboardType.Email
                Kind.PASSWORD -> KeyboardType.Password
                else -> KeyboardType.Text
            },
            imeAction = when {
                item.kind == Kind.LINES -> ImeAction.Default
                next != null -> ImeAction.Next
                submits -> ImeAction.Go
                else -> ImeAction.Done
            },
        ),
        keyboardActions = KeyboardActions(
            onNext = { next?.requestFocus() },
            onGo = {
                keyboard?.hide()
                model.press(screen, screen.submit)
            },
        ),
        singleLine = item.kind != Kind.LINES,
        minLines = if (item.kind == Kind.LINES) 4 else 1,
        maxLines = if (item.kind == Kind.LINES) 12 else 1,
    )
}

/// Looks like a field, and opens something to choose from.
@Composable
private fun Chooser(label: String, value: String, role: Role, modifier: Modifier, open: () -> Unit) {
    Surface(
        open, modifier.semantics { this.role = role }, shape = OutlinedTextFieldDefaults.shape,
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
    ) {
        Row(Modifier.heightIn(min = 56.dp).padding(16.dp, 8.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text(label, color = quiet(), style = MaterialTheme.typography.bodySmall)
                Text(value)
            }
            Icon(DOWN, contentDescription = null, tint = quiet())
        }
    }
}

@Composable
private fun Choice(model: Model, screen: Screen, item: Item, modifier: Modifier) {
    var isOpen by rememberSaveable { mutableStateOf(false) }
    val options = if (item.isOptional) listOf(Option(null, "None")) + item.options else item.options
    val chosen = options.find { it.id == item.number }
    val choose = { option: Option ->
        isOpen = false
        model.press(screen, item.key, option.id?.toString() ?: "")
    }
    Box(modifier) {
        Chooser(item.label, chosen?.label ?: "Choose", Role.DropdownList, Modifier.fillMaxWidth()) { isOpen = true }
        if (options.size <= 8) {
            DropdownMenu(isOpen, { isOpen = false }) {
                if (item.options.isEmpty()) DropdownMenuItem({ Text("There is nothing to choose from yet.") }, {}, enabled = false)
                for (option in options) {
                    DropdownMenuItem(
                        { Text(option.label) }, { choose(option) }, Modifier.semantics { selected = option == chosen },
                        trailingIcon = if (option == chosen) { { Icon(CHECK, contentDescription = null) } } else null,
                    )
                }
            }
        } else if (isOpen) {
            AlertDialog(
                onDismissRequest = { isOpen = false },
                title = { Text(item.label) },
                text = {
                    LazyColumn(state = rememberLazyListState(maxOf(0, options.indexOf(chosen)))) {
                        items(options) { option ->
                            Row(
                                Modifier.fillMaxWidth().selectable(option == chosen, role = Role.RadioButton) { choose(option) }
                                    .heightIn(min = 48.dp),
                                Arrangement.spacedBy(16.dp), Alignment.CenterVertically,
                            ) {
                                RadioButton(option == chosen, onClick = null)
                                Text(option.label, style = MaterialTheme.typography.bodyLarge)
                            }
                        }
                    }
                },
                confirmButton = { TextButton({ isOpen = false }) { Text("Cancel") } },
            )
        }
    }
}

private const val DAY = 86_400_000L

/// Nothing for a time that no calendar shows.
private fun timeAt(seconds: Long): ZonedDateTime? =
    try {
        Instant.ofEpochSecond(seconds).atZone(ZoneId.systemDefault()).takeIf { it.year in 1..9999 }
    } catch (e: DateTimeException) {
        null
    }

/// A date, and then a time of that day.
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun Time(model: Model, screen: Screen, item: Item, modifier: Modifier) {
    val context = LocalContext.current
    val now = item.number?.let(::timeAt)
    var isOpen by rememberSaveable { mutableStateOf(false) }
    var day by rememberSaveable { mutableStateOf<Long?>(null) } // counted from 1970, once it's chosen
    val close = {
        isOpen = false
        day = null
    }
    val shown = when {
        now != null -> {
            val date = Date.from(now.toInstant())
            "${DateFormat.getMediumDateFormat(context).format(date)}, ${DateFormat.getTimeFormat(context).format(date)}"
        }
        item.number != null -> item.number.toString()
        else -> if (item.isOptional) "None" else "Choose"
    }
    Chooser(item.label, shown, Role.Button, modifier) { isOpen = true }
    if (!isOpen) return
    val start = remember { now ?: ZonedDateTime.now() }
    val chosen = day
    if (chosen == null) {
        // The picker works with the days of UTC, whatever the phone's time zone is.
        val dates = rememberDatePickerState(
            start.toLocalDate().toEpochDay() * DAY, yearRange = minOf(1900, start.year)..maxOf(2100, start.year),
        )
        DatePickerDialog(
            onDismissRequest = close,
            confirmButton = {
                val picked = dates.selectedDateMillis
                TextButton({ if (picked != null) day = Math.floorDiv(picked, DAY) }, enabled = picked != null) { Text("Next") }
            },
            dismissButton = {
                if (item.isOptional && item.number != null) {
                    TextButton({
                        close()
                        model.press(screen, item.key)
                    }) { Text("Remove") }
                }
                TextButton(close) { Text("Cancel") }
            },
        ) { DatePicker(dates, Modifier.verticalScroll(rememberScrollState())) }
    } else {
        val time = rememberTimePickerState(start.hour, start.minute, DateFormat.is24HourFormat(context))
        AlertDialog(
            onDismissRequest = close,
            text = { TimePicker(time) },
            confirmButton = {
                TextButton({
                    close()
                    val made = LocalDate.ofEpochDay(chosen).atTime(time.hour, time.minute)
                    // The picker doesn't know seconds, nor which of two equal times is meant when the clocks go back.
                    val isSame = now != null && now.toLocalDateTime().truncatedTo(ChronoUnit.MINUTES) == made
                    if (!isSame) model.press(screen, item.key, made.atZone(ZoneId.systemDefault()).toEpochSecond().toString())
                }) { Text("OK") }
            },
            dismissButton = { TextButton({ day = null }) { Text("Back") } },
        )
    }
}

// The few icons, so that the app doesn't need a library of them.

private fun icon(name: String, path: String, turns: Boolean = false): ImageVector =
    ImageVector.Builder(name, 24.dp, 24.dp, 24f, 24f, autoMirror = turns).addPath(addPathNodes(path), fill = SolidColor(Color.Black)).build()

private val BACK = icon("back", "M21 11H7.4l5.3-5.3L11.3 4.3L3.6 12l7.7 7.7l1.4-1.4L7.4 13H21z", turns = true) // where text goes from right to left
private val CLOSE = icon("close", "M6.4 5L12 10.6L17.6 5L19 6.4L13.4 12L19 17.6L17.6 19L12 13.4L6.4 19L5 17.6L10.6 12L5 6.4z")
private val PLUS = icon("plus", "M11 5h2v6h6v2h-6v6h-2v-6H5v-2h6z")
private val DOWN = icon("down", "M7 10h10l-5 5z")
private val CHECK = icon("check", "M9 16.2L4.8 12L3.4 13.4L9 19L21 7L19.6 5.6z")
private val RECORDS = icon("records", "M4 6h16v2H4zM4 11h16v2H4zM4 16h16v2H4z")
private val PERSON = icon("person", "M12 4a4 4 0 1 0 0 8a4 4 0 1 0 0 -8zM4 20v-1c0-3 4-5 8-5s8 2 8 5v1z")
private val MORE = icon("more", "M6 10a2 2 0 1 0 0 4a2 2 0 1 0 0 -4zM12 10a2 2 0 1 0 0 4a2 2 0 1 0 0 -4zM18 10a2 2 0 1 0 0 4a2 2 0 1 0 0 -4z")

private fun iconOf(symbol: Symbol): ImageVector = when (symbol) {
    Symbol.RECORDS -> RECORDS
    Symbol.PERSON -> PERSON
    Symbol.MORE -> MORE
}

// Material's own colours, for an app that has none.
private val LIGHT = lightColorScheme()
private val DARK = darkColorScheme()
