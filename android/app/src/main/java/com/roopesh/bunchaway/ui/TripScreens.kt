package com.roopesh.bunchaway.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.rounded.ReceiptLong
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.Luggage
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.PersonAdd
import androidx.compose.material.icons.rounded.Place as PlaceIcon
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SelectableDates
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.navigation.NavHostController
import com.roopesh.bunchaway.AppViewModel
import com.roopesh.bunchaway.data.Cost
import com.roopesh.bunchaway.data.Member
import com.roopesh.bunchaway.data.Place
import com.roopesh.bunchaway.data.Trip
import com.roopesh.bunchaway.data.TripSums
import com.roopesh.bunchaway.data.absolute
import com.roopesh.bunchaway.data.dateRange
import com.roopesh.bunchaway.data.evenShares
import com.roopesh.bunchaway.data.money
import com.roopesh.bunchaway.data.parseCents
import com.roopesh.bunchaway.data.plural
import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.YearMonth
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import java.time.format.TextStyle as DayStyle
import java.time.temporal.WeekFields
import java.util.Locale

private enum class Tab(val label: String, val icon: ImageVector) {
    Trip("Trip", Icons.Rounded.Luggage),
    Dates("Dates", Icons.Rounded.CalendarMonth),
    Place("Place", Icons.Rounded.PlaceIcon),
    Costs("Costs", Icons.AutoMirrored.Rounded.ReceiptLong),
}

@Composable
fun TripScreen(app: AppViewModel, nav: NavHostController, trip: Trip) {
    var tab by rememberSaveable { mutableStateOf(Tab.entries.firstOrNull { it.name.equals(app.demoScreen, ignoreCase = true) } ?: Tab.Trip) }
    val me = trip.me(app.userId) ?: return
    val sums = app.sums[trip.id] ?: TripSums()
    StatusBar(darkIcons = tab != Tab.Trip)
    Column(Modifier.fillMaxSize().background(Mist).imePadding()) {
        Box(Modifier.weight(1f)) {
            when (tab) {
                Tab.Trip -> Overview(app, nav, trip, sums) { tab = it }
                Tab.Dates -> Dates(app, trip, sums, me)
                Tab.Place -> Places(app, trip, me)
                Tab.Costs -> Costs(app, nav, trip, sums, me)
            }
            TopButtons {
                RoundButton(Icons.AutoMirrored.Rounded.ArrowBack, "Your trips", { nav.popBackStack() })
                Gap()
                if (tab == Tab.Trip) {
                    RoundButton(Icons.Rounded.PersonAdd, "Invite friends", { nav.navigate("people/${trip.id}") })
                    TripMenu(app, nav, trip, me)
                }
                if (tab == Tab.Costs) RoundButton(Icons.Rounded.Add, "Add a cost", { nav.navigate("cost/${trip.id}") }, tint = true)
            }
        }
        NavigationBar(containerColor = Color.White) {
            Tab.entries.forEach {
                NavigationBarItem(tab == it, { tab = it }, { Icon(it.icon, contentDescription = null) }, label = { Text(it.label) })
            }
        }
    }
}

@Composable
private fun TripMenu(app: AppViewModel, nav: NavHostController, trip: Trip, me: Member) {
    var open by remember { mutableStateOf(false) }
    var leaving by remember { mutableStateOf(false) }
    var deleting by remember { mutableStateOf(false) }
    Box {
        RoundButton(Icons.Rounded.MoreHoriz, "More", { open = true })
        DropdownMenu(open, { open = false }) {
            if (me.role == "organizer") DropdownMenuItem({ Text("Edit trip") }, { open = false; nav.navigate("edit/${trip.id}") })
            DropdownMenuItem({ Text("Leave trip", color = Danger) }, { open = false; leaving = true })
            if (me.role == "organizer") DropdownMenuItem({ Text("Delete trip", color = Danger) }, { open = false; deleting = true })
        }
    }
    val back = { nav.popBackStack("trips", inclusive = false); Unit }
    val next = trip.people.firstOrNull { it.id != me.id }
    if (leaving) Confirm(
        "Leave ${trip.name}?",
        when {
            next == null -> "You're the only one here, so the trip is deleted."
            me.role == "organizer" -> "${next.name} becomes the organizer. Your votes and free days are deleted, and costs you're part of stay."
            else -> "Your votes and free days are deleted. Costs you're part of stay, so everyone's sums still add up."
        },
        "Leave", { leaving = false },
    ) { app.leave(trip, back) }
    if (deleting) Confirm("Delete ${trip.name}?", "The trip and its costs are deleted for everyone. This can't be undone.", "Delete", { deleting = false }) { app.deleteTrip(trip, back) }
}

// Overview

@Composable
private fun Overview(app: AppViewModel, nav: NavHostController, trip: Trip, sums: TripSums, open: (Tab) -> Unit) {
    val friends = trip.friends(app.userId)
    val people = trip.people.map(friends::of)
    val best = sums.bestDates.firstOrNull()
    val start = trip.start ?: best?.start
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        Box(Modifier.fillMaxWidth().height(400.dp)) {
            CoverImage(Cover.of(trip.cover).image, Modifier.fillMaxSize())
            Box(Modifier.fillMaxSize().scrim(0.3f))
            Column(Modifier.align(Alignment.BottomStart).padding(start = 20.dp, end = 20.dp, bottom = 46.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(trip.name, style = Display, color = Color.White)
                Text(trip.subtitle(), fontSize = 17.sp, lineHeight = 23.sp, color = Color.White)
                Avatars(
                    people, 42.dp,
                    Modifier.padding(top = 10.dp).clip(RoundedCornerShape(21.dp)).clickable(onClickLabel = "See the people on this trip") { nav.navigate("people/${trip.id}") },
                )
            }
        }
        Column(Modifier.offset(y = (-26).dp).padding(horizontal = 16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Surface({ open(Tab.Dates) }, Modifier.fillMaxWidth(), shape = RoundedCornerShape(28.dp), color = Color.White, shadowElevation = 2.dp) {
                Column(Modifier.padding(20.dp)) {
                    Text(start?.let { dateRange(it, trip.nights) } ?: "No dates yet", style = Title.copy(fontSize = 24.sp, lineHeight = 29.sp))
                    Text(datesNote(trip, sums, app.userId), style = Small.copy(fontSize = 15.sp))
                    if (start != null) Row(Modifier.padding(top = 14.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        for (i in 0..minOf(trip.nights, 3)) {
                            val day = start.plusDays(i.toLong())
                            Column(Modifier.weight(1f).clip(RoundedCornerShape(16.dp)).background(Fill).padding(horizontal = 9.dp, vertical = 10.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                                Text(day.dayOfWeek.getDisplayName(DayStyle.SHORT, Locale.getDefault()), fontSize = 13.sp, color = Muted)
                                Text("${day.dayOfMonth}", style = Title.copy(fontSize = 24.sp, lineHeight = 29.sp))
                                Strap(people, { trip.member(it.id)?.isFree(day) == true }, Modifier.padding(top = 5.dp).fillMaxWidth().height(8.dp))
                            }
                        }
                    }
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                val ranked = visiblePlaces(app, trip).sortedByDescending { it.votes.size }
                val top = trip.place ?: ranked.firstOrNull()
                val tied = trip.place == null && ranked.size > 1 && ranked[0].votes.size == ranked[1].votes.size
                Surface({ open(Tab.Place) }, Modifier.weight(1f).height(186.dp), shape = RoundedCornerShape(28.dp)) {
                    Box {
                        CoverImage(Cover.of(trip.cover).image, Modifier.fillMaxSize())
                        Box(Modifier.fillMaxSize().scrim(0.2f, 0.8f))
                        if (top != null && !tied) Avatars(top.votes.map { friends.of(it.memberId) }, 28.dp, Modifier.padding(14.dp), most = 4)
                        Column(Modifier.align(Alignment.BottomStart).padding(16.dp)) {
                            Text(if (top == null) "Add a place" else if (tied) "Tied vote" else top.name, style = Title.copy(fontSize = 22.sp, lineHeight = 27.sp), color = Color.White, maxLines = 2, overflow = TextOverflow.Ellipsis)
                            Text(
                                if (trip.place != null) "You're going" else if (top == null) "Nothing suggested yet" else if (tied) "Break the tie" else "Ahead with ${plural(top.votes.size, "vote")}",
                                fontSize = 14.sp, color = Color.White,
                            )
                        }
                    }
                }
                val mine = sums.balances.firstOrNull { it.memberId == trip.me(app.userId)?.id }?.cents ?: 0
                Surface({ open(Tab.Costs) }, Modifier.weight(1f).height(186.dp), shape = RoundedCornerShape(28.dp)) {
                    Column(Modifier.background(Brush.verticalGradient(listOf(Color(0xFFFFE3A3), Color(0xFFFFC2A6)))).padding(16.dp)) {
                        Text(if (trip.costs.isEmpty()) "Nothing added yet" else "${plural(trip.costs.size, "cost")} added", fontSize = 15.sp, color = Ink)
                        Spacer(Modifier.weight(1f))
                        Text(balanceWords(trip, mine), fontSize = 14.sp, color = Ink)
                        Text(money(mine.absolute(), trip.currency), fontSize = 27.sp, lineHeight = 33.sp, fontWeight = FontWeight.Bold, color = Ink, maxLines = 1)
                    }
                }
            }
        }
    }
}

private fun organizerName(trip: Trip, userId: String?) = trip.organizer?.let { if (it.userId == userId) "You" else it.name } ?: "The organizer"

private fun datesNote(trip: Trip, sums: TripSums, userId: String?): String {
    val who = organizerName(trip, userId)
    val best = sums.bestDates.firstOrNull()
    return when {
        trip.start != null -> "$who set the dates"
        best == null -> "Tap ${trip.nights + 1} days in a row that work for you"
        best.freeMembers.size == trip.people.size -> if (trip.people.size == 1) "You're free the whole time" else "Everyone is free"
        else -> "${best.freeMembers.size} of ${trip.people.size} free the whole time"
    }
}

private fun balanceWords(trip: Trip, cents: Long) = when {
    cents > 0 -> "You're owed"
    cents < 0 -> "You owe"
    trip.costs.isEmpty() -> "No costs yet"
    else -> "You're all square"
}

/** Places from people you blocked are hidden, unless the organizer picked one. */
private fun visiblePlaces(app: AppViewModel, trip: Trip): List<Place> =
    trip.places.filter { it.id == trip.placeId || trip.member(it.suggestedBy)?.userId !in app.blocked }.sortedWith(compareBy({ it.createdAt }, { it.id }))

// Dates

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun Dates(app: AppViewModel, trip: Trip, sums: TripSums, me: Member) {
    val friends = trip.friends(app.userId)
    val people = trip.people.map(friends::of)
    val iOrganize = me.role == "organizer"
    val best = sums.bestDates.firstOrNull()
    val start = trip.start ?: best?.start
    val end = start?.plusDays(trip.nights.toLong())
    val today = LocalDate.now()
    // Opens on the month that matters, then stays where the person leaves it
    var picked by rememberSaveable { mutableStateOf<String?>(null) }
    val month = picked?.let(YearMonth::parse) ?: YearMonth.from(start ?: today)
    var choosing by remember { mutableStateOf(false) }

    Column(
        Modifier.fillMaxSize().background(Color.White).verticalScroll(rememberScrollState()).statusBarsPadding().padding(start = 20.dp, end = 20.dp, top = 72.dp, bottom = 24.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Text("When are you free?", style = Heading)
        Text("Tap the days that work for you. Each color is one friend.", style = Body)
        FlowRow(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            people.forEach {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Box(Modifier.size(12.dp).clip(RoundedCornerShape(3.dp)).background(it.color))
                    Text(it.name, style = Small, color = Ink)
                }
            }
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(month.format(DateTimeFormatter.ofPattern("MMMM yyyy")), Modifier.weight(1f), style = Title)
            IconButton({ picked = "${month.minusMonths(1)}" }, enabled = month > YearMonth.from(today)) { Icon(Icons.AutoMirrored.Rounded.KeyboardArrowLeft, "Earlier month") }
            IconButton({ picked = "${month.plusMonths(1)}" }) { Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, "Later month") }
        }
        Calendar(month, start, end) { day, inTrip, shape ->
            val mine = me.isFree(day)
            val free = people.filter { trip.member(it.id)?.isFree(day) == true }
            val past = day < today
            Column(
                Modifier.fillMaxWidth().height(56.dp).clip(shape)
                    .background(if (inTrip) Ink else if (mine) Color(0xFFFFF0C2) else Color.Transparent)
                    .toggleable(mine, enabled = !past, role = Role.Checkbox) { app.toggleDay(trip, me, day) }
                    .semantics {
                        contentDescription = day.format(DateTimeFormatter.ofPattern("MMMM d")) + ", ${free.size} of ${people.size} free" + if (mine) ", including you" else ""
                    }
                    .padding(start = 6.dp, end = 6.dp, top = 6.dp, bottom = 8.dp)
                    .alpha(if (past) 0.4f else 1f),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.SpaceBetween,
            ) {
                Text("${day.dayOfMonth}", fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = if (inTrip) Color.White else Ink)
                Strap(people, { it in free }, Modifier.fillMaxWidth().height(10.dp), off = if (inTrip) Color(0xFF3D586A) else NotYet, gap = 1.dp)
            }
        }
        Row(Modifier.padding(top = 6.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Column(Modifier.weight(1f)) {
                Text(start?.let { dateRange(it, trip.nights) } ?: "No match yet", style = Title)
                val note = datesNote(trip, sums, app.userId)
                Text(if (iOrganize || trip.start != null) note else "$note. ${organizerName(trip, app.userId)} sets the dates.", style = Small)
            }
            if (iOrganize) SmallButton(if (trip.start == null) "Set dates" else "Change", { choosing = true })
        }
    }
    if (choosing) ChooseDates(app, trip, sums) { choosing = false }
}

/** A month of days. The trip's days join up into one band. */
@Composable
private fun Calendar(month: YearMonth, start: LocalDate?, end: LocalDate?, cell: @Composable (LocalDate, Boolean, RoundedCornerShape) -> Unit) {
    val firstDay: DayOfWeek = WeekFields.of(Locale.getDefault()).firstDayOfWeek
    val week = List(7) { firstDay.plus(it.toLong()) }
    val blanks = week.indexOf(month.atDay(1).dayOfWeek)
    val cells = List<LocalDate?>(blanks) { null } + List(month.lengthOfMonth()) { month.atDay(it + 1) }
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Row {
            week.forEach { Text(it.getDisplayName(DayStyle.SHORT, Locale.getDefault()), Modifier.weight(1f), fontSize = 13.sp, color = Muted, textAlign = TextAlign.Center) }
        }
        cells.chunked(7).forEach { row ->
            Row {
                for (i in 0..6) {
                    val day = row.getOrNull(i)
                    Box(Modifier.weight(1f)) {
                        if (day != null) {
                            val inTrip = start != null && end != null && day in start..end
                            val left = if (!inTrip || day == start || i == 0) 14.dp else 0.dp
                            val right = if (!inTrip || day == end || i == 6) 14.dp else 0.dp
                            cell(day, inTrip, RoundedCornerShape(topStart = left, bottomStart = left, topEnd = right, bottomEnd = right))
                        }
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ChooseDates(app: AppViewModel, trip: Trip, sums: TripSums, close: () -> Unit) {
    var calendar by remember { mutableStateOf(false) }
    val set = { day: LocalDate? -> app.setStart(trip, day); close() }
    if (!calendar) {
        ModalBottomSheet(close, containerColor = Color.White) {
            Column(Modifier.verticalScroll(rememberScrollState()).navigationBarsPadding().padding(horizontal = 20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("Set the dates", style = Title)
                Text(if (sums.bestDates.isEmpty()) "Nobody has marked ${trip.nights + 1} days in a row yet. You can still pick any day." else "These suit the most people.", style = Body)
                sums.bestDates.forEach { option ->
                    Surface({ set(option.start) }, Modifier.fillMaxWidth(), shape = RoundedCornerShape(20.dp), color = if (option.startDate == trip.startDate) Color(0xFFDCEBF1) else Fill) {
                        Column(Modifier.padding(16.dp)) {
                            Text(dateRange(option.start, trip.nights), style = RowTitle)
                            Text("${option.freeMembers.size} of ${trip.people.size} free the whole time", style = Small)
                        }
                    }
                }
                BigButton("Pick another first day", { calendar = true }, Modifier.padding(top = 6.dp))
                if (trip.start != null) TextButton({ set(null) }, Modifier.align(Alignment.CenterHorizontally)) { Text("Clear the dates", color = Danger) }
                Spacer(Modifier.height(12.dp))
            }
        }
    } else {
        val today = LocalDate.now().atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli()
        val state = rememberDatePickerState(
            initialSelectedDateMillis = (trip.start ?: sums.bestDates.firstOrNull()?.start)?.atStartOfDay(ZoneOffset.UTC)?.toInstant()?.toEpochMilli(),
            selectableDates = object : SelectableDates {
                override fun isSelectableDate(utcTimeMillis: Long) = utcTimeMillis >= today
            },
        )
        DatePickerDialog(
            onDismissRequest = close,
            confirmButton = {
                TextButton({ state.selectedDateMillis?.let { set(Instant.ofEpochMilli(it).atZone(ZoneOffset.UTC).toLocalDate()) } }, enabled = state.selectedDateMillis != null) { Text("Set dates") }
            },
            dismissButton = { TextButton(close) { Text("Cancel") } },
        ) { DatePicker(state) }
    }
}

// Places

@Composable
private fun Places(app: AppViewModel, trip: Trip, me: Member) {
    val friends = trip.friends(app.userId)
    val iOrganize = me.role == "organizer"
    val places = visiblePlaces(app, trip)
    val ranked = places.sortedByDescending { it.votes.size }
    val lead = ranked.firstOrNull()?.takeIf { it.votes.isNotEmpty() && (ranked.size == 1 || it.votes.size > ranked[1].votes.size) }
    var suggestion by rememberSaveable { mutableStateOf("") }
    val add = {
        if (suggestion.isNotBlank()) {
            app.addPlace(trip, suggestion.trim())
            suggestion = ""
        }
    }
    Column(Modifier.fillMaxSize()) {
        Column(
            Modifier.weight(1f).verticalScroll(rememberScrollState()).statusBarsPadding().padding(start = 16.dp, end = 16.dp, top = 72.dp, bottom = 16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Column(Modifier.padding(horizontal = 4.dp)) {
                Text("Where to?", style = Heading)
                Text(if (places.isEmpty()) "No places yet. Suggest the first one." else "Vote for every place you'd be happy with.", style = Body.copy(fontSize = 17.sp))
            }
            places.forEach { place -> PlaceCard(app, trip, place, me, friends, iOrganize) }
            Panel {
                Row(Modifier.padding(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    BasicTextField(
                        suggestion, { suggestion = it.take(60) },
                        Modifier.weight(1f).padding(horizontal = 14.dp).semantics { contentDescription = "Suggest a place" },
                        singleLine = true,
                        textStyle = RowTitle,
                        cursorBrush = SolidColor(Lagoon),
                        keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Words, imeAction = ImeAction.Done),
                        keyboardActions = KeyboardActions { add() },
                        decorationBox = { field ->
                            Box {
                                if (suggestion.isEmpty()) Text("Suggest a place", style = RowTitle, color = Muted)
                                field()
                            }
                        },
                    )
                    IconButton(add, Modifier.clip(CircleShape).background(Color(0xFFE3EBF1))) { Icon(Icons.Rounded.Add, "Add this place") }
                }
            }
        }
        val chosen = trip.place
        if (chosen != null || lead != null) Accessory {
            Column(Modifier.weight(1f)) {
                Text(chosen?.name ?: "${lead?.name} is ahead", style = RowTitle, maxLines = 1, overflow = TextOverflow.Ellipsis)
                val who = organizerName(trip, app.userId)
                Text(
                    when {
                        chosen != null -> "$who picked the place"
                        iOrganize -> plural(lead?.votes?.size ?: 0, "vote")
                        else -> "${plural(lead?.votes?.size ?: 0, "vote")}. $who picks the final place."
                    },
                    style = Small,
                )
            }
            if (iOrganize) SmallButton(if (chosen != null) "Change" else "Pick this", { app.setPlace(trip, if (chosen != null) null else lead) })
        }
    }
}

@Composable
private fun PlaceCard(app: AppViewModel, trip: Trip, place: Place, me: Member, friends: Map<String, Friend>, iOrganize: Boolean) {
    val voted = place.votes.any { it.memberId == me.id }
    val canDelete = iOrganize || place.suggestedBy == me.id
    var menu by remember { mutableStateOf(false) }
    Surface(Modifier.fillMaxWidth().height(200.dp), shape = RoundedCornerShape(32.dp), shadowElevation = 4.dp) {
        Box {
            CoverImage(Cover.of(trip.cover).image, Modifier.fillMaxSize())
            Box(Modifier.fillMaxSize().scrim(0.2f, 0.78f))
            Row(Modifier.align(Alignment.TopEnd).padding(12.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                if (canDelete) Box {
                    RoundButton(Icons.Rounded.MoreHoriz, "More options for ${place.name}", { menu = true })
                    DropdownMenu(menu, { menu = false }) {
                        if (iOrganize && trip.placeId != place.id) DropdownMenuItem({ Text("Make this the place") }, { menu = false; app.setPlace(trip, place) })
                        DropdownMenuItem({ Text("Remove suggestion", color = Danger) }, { menu = false; app.deletePlace(trip, place) })
                    }
                }
                Surface(
                    checked = voted,
                    onCheckedChange = { app.toggleVote(trip, place, me) },
                    modifier = Modifier.semantics { contentDescription = if (voted) "Remove your vote for ${place.name}" else "Vote for ${place.name}" },
                    shape = RoundedCornerShape(24.dp),
                    color = if (voted) Color.White else Color(0xFF0A1C2C).copy(alpha = 0.62f),
                    contentColor = if (voted) Color(0xFFC2304A) else Color.White,
                ) {
                    Row(Modifier.heightIn(min = 48.dp).padding(horizontal = 15.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                        Icon(if (voted) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder, null, Modifier.size(20.dp))
                        Text(if (voted) "Voted" else "Vote", fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                    }
                }
            }
            Row(Modifier.align(Alignment.BottomStart).padding(horizontal = 20.dp, vertical = 18.dp), verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Column(Modifier.weight(1f)) {
                    Text(place.name, fontSize = 28.sp, lineHeight = 33.sp, fontWeight = FontWeight.Bold, letterSpacing = (-0.7).sp, color = Color.White, maxLines = 2, overflow = TextOverflow.Ellipsis)
                    val by = friends.of(place.suggestedBy)
                    Text(if (by.isMe) "Your suggestion" else "${by.name}'s suggestion", fontSize = 15.sp, color = Color.White)
                }
                Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Avatars(place.votes.map { friends.of(it.memberId) }, 32.dp, most = 4)
                    Text(if (place.votes.isEmpty()) "No votes yet" else plural(place.votes.size, "vote"), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Color.White)
                }
            }
        }
    }
}

/** The bar above the tabs with the one thing to do next. */
@Composable
private fun Accessory(content: @Composable androidx.compose.foundation.layout.RowScope.() -> Unit) {
    Surface(Modifier.padding(horizontal = 16.dp, vertical = 8.dp).fillMaxWidth(), shape = RoundedCornerShape(30.dp), color = Color.White, shadowElevation = 6.dp) {
        Row(Modifier.heightIn(min = 60.dp).padding(start = 20.dp, end = 8.dp, top = 8.dp, bottom = 8.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp), content = content)
    }
}

// Costs

@Composable
private fun Costs(app: AppViewModel, nav: NavHostController, trip: Trip, sums: TripSums, me: Member) {
    val friends = trip.friends(app.userId)
    val mine = sums.balances.firstOrNull { it.memberId == me.id }?.cents ?: 0
    var opened by remember { mutableStateOf<Cost?>(null) }
    Column(Modifier.fillMaxSize()) {
        Box(Modifier.weight(1f).verticalScroll(rememberScrollState())) {
            CoverImage(Cover.of(trip.cover).soft, Modifier.fillMaxWidth().height(330.dp))
            Box(Modifier.fillMaxWidth().height(331.dp).background(Brush.verticalGradient(listOf(Mist.copy(alpha = 0.4f), Mist.copy(alpha = 0.7f), Mist))))
            Column(Modifier.fillMaxWidth().statusBarsPadding().padding(start = 16.dp, end = 16.dp, top = 76.dp, bottom = 16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                Column(Modifier.fillMaxWidth().padding(bottom = 6.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                    Text(balanceWords(trip, mine), fontSize = 17.sp, fontWeight = FontWeight.Medium, color = Ink)
                    Text(money(mine.absolute(), trip.currency), fontSize = 54.sp, lineHeight = 64.sp, fontWeight = FontWeight.Bold, letterSpacing = (-2).sp, color = Ink, maxLines = 1)
                }
                if (trip.costs.isEmpty()) Panel {
                    Column(Modifier.padding(22.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                        Text("Add the first thing someone paid for. Everyone's share is worked out for you.", style = Body)
                        BigButton("Add a cost", { nav.navigate("cost/${trip.id}") })
                    }
                } else {
                    BalancesPanel(trip, sums, friends)
                    Panel {
                        Column(Modifier.padding(horizontal = 18.dp, vertical = 6.dp)) {
                            trip.costs.sortedByDescending { it.createdAt }.forEach { cost ->
                                val payer = friends.of(cost.paidBy)
                                val share = cost.shares.firstOrNull { it.memberId == me.id }?.cents
                                Row(
                                    Modifier.fillMaxWidth().clickable(onClickLabel = "See this cost") { opened = cost }.heightIn(min = 72.dp),
                                    verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp),
                                ) {
                                    Avatar(payer, 42.dp)
                                    Column(Modifier.weight(1f)) {
                                        Text(cost.what, style = RowTitle, maxLines = 2, overflow = TextOverflow.Ellipsis)
                                        Text("${payer.name} paid", style = Small)
                                    }
                                    Column(horizontalAlignment = Alignment.End) {
                                        Text(money(cost.amountCents, trip.currency), style = RowTitle)
                                        Text(if (share == null) "Not yours" else "Yours ${money(share, trip.currency)}", style = Small)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        if (trip.costs.isNotEmpty() || trip.payments.isNotEmpty()) Accessory {
            val count = sums.settlements.size
            Text(if (count == 0) "Everyone is square" else plural(count, "payment") + (if (count == 1) " settles" else " settle") + " it all", Modifier.weight(1f), style = RowTitle)
            SmallButton("Settle up", { nav.navigate("settle/${trip.id}") })
        }
    }
    opened?.let { cost ->
        val canDelete = me.role == "organizer" || me.id == cost.addedBy || me.id == cost.paidBy
        AlertDialog(
            onDismissRequest = { opened = null },
            title = { Text("${cost.what}, ${money(cost.amountCents, trip.currency)}") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text("${friends.of(cost.paidBy).name} paid. Split between:")
                    cost.shares.forEach { Text("${friends.of(it.memberId).name}: ${money(it.cents, trip.currency)}") }
                }
            },
            confirmButton = { TextButton({ opened = null }) { Text("Done") } },
            dismissButton = { if (canDelete) TextButton({ opened = null; app.deleteCost(trip, cost.id) }) { Text("Delete cost", color = Danger) } },
        )
    }
}

@Composable
private fun BalancesPanel(trip: Trip, sums: TripSums, friends: Map<String, Friend>) {
    val most = sums.balances.maxOfOrNull { it.cents.absolute() }?.coerceAtLeast(1) ?: 1
    Panel {
        Column(Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Row(Modifier.padding(start = 48.dp)) {
                Text("Owes", Modifier.weight(1f), fontSize = 13.sp, color = Muted)
                Text("Gets back", fontSize = 13.sp, color = Muted)
            }
            sums.balances.forEach { balance ->
                val friend = friends.of(balance.memberId)
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Avatar(friend, 36.dp)
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                        Row {
                            Text(friend.name, Modifier.weight(1f), fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Text((if (balance.cents > 0) "+" else "") + money(balance.cents, trip.currency), fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = if (balance.cents == 0L) Muted else Ink)
                        }
                        BoxWithConstraints(Modifier.fillMaxWidth().height(10.dp).clip(RoundedCornerShape(5.dp)).background(Fill)) {
                            val half = maxWidth / 2
                            val bar = half * (balance.cents.absolute().toFloat() / most)
                            Box(Modifier.offset(x = if (balance.cents < 0) half - bar else half).width(bar).fillMaxHeight().background(friend.color))
                            Box(Modifier.offset(x = half).width(1.dp).fillMaxHeight().background(Color(0xFFA9B9C5)))
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun AddCostScreen(app: AppViewModel, nav: NavHostController, trip: Trip) {
    val me = trip.me(app.userId) ?: return
    val friends = trip.friends(app.userId)
    val people = trip.people.map(friends::of)
    var amount by rememberSaveable { mutableStateOf("") }
    var what by rememberSaveable { mutableStateOf("") }
    var payer by rememberSaveable { mutableStateOf(me.id) }
    var leftOut by rememberSaveable { mutableStateOf(listOf<String>()) }
    var problem by remember { mutableStateOf<String?>(null) }
    val split = people.filter { it.id !in leftOut }
    val cents = parseCents(amount)
    val shares = split.map { it.id }.zip(evenShares(cents ?: 0, split.size)).toMap()
    StatusBar(darkIcons = true)
    Box(Modifier.fillMaxSize()) {
        CoverImage(Cover.of(trip.cover).soft, Modifier.fillMaxSize())
        Box(Modifier.fillMaxSize().background(Mist.copy(alpha = 0.45f)))
        Column(Modifier.fillMaxSize().statusBarsPadding().imePadding().padding(top = 72.dp)) {
            Text("Amount in ${trip.currency}", Modifier.fillMaxWidth(), style = Small.copy(fontSize = 15.sp, fontWeight = FontWeight.SemiBold), color = Ink, textAlign = TextAlign.Center)
            BasicTextField(
                amount, { if (Regex("""\d{0,6}([.,]\d{0,2})?""").matches(it)) { amount = it; problem = null } },
                Modifier.fillMaxWidth().padding(vertical = 6.dp).semantics { contentDescription = "Amount" },
                singleLine = true,
                textStyle = Heading.copy(fontSize = 64.sp, lineHeight = 74.sp, letterSpacing = (-2).sp, textAlign = TextAlign.Center),
                cursorBrush = SolidColor(Lagoon),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                decorationBox = { field ->
                    Box(contentAlignment = Alignment.Center) {
                        if (amount.isEmpty()) Text("0.00", style = Heading.copy(fontSize = 64.sp, lineHeight = 74.sp, letterSpacing = (-2).sp), color = Muted.copy(alpha = 0.6f))
                        field()
                    }
                },
            )
            Surface(Modifier.weight(1f).fillMaxWidth(), shape = RoundedCornerShape(topStart = 38.dp, topEnd = 38.dp), color = Color.White, shadowElevation = 8.dp) {
                Column(Modifier.verticalScroll(rememberScrollState()).navigationBarsPadding().padding(20.dp), verticalArrangement = Arrangement.spacedBy(20.dp)) {
                    OutlinedTextField(
                        what, { what = it.take(60); problem = null }, Modifier.fillMaxWidth(), singleLine = true,
                        label = { Text("What was it for?") }, placeholder = { Text("Groceries") },
                        keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Sentences),
                    )
                    Text("Who paid?", style = RowTitle)
                    Picker(people, { it.id == payer }, { null }) { payer = it.id }
                    Text(
                        when (split.size) {
                            0 -> "Pick at least one person"
                            1 -> "All of it is for 1 person"
                            else -> "Split evenly between ${split.size} people"
                        },
                        style = RowTitle,
                    )
                    Picker(people, { it.id !in leftOut }, { f -> if (f.id in leftOut) "Not in" else if (cents == null) "In" else money(shares[f.id] ?: 0, trip.currency) }) {
                        leftOut = if (it.id in leftOut) leftOut - it.id else leftOut + it.id
                        problem = null
                    }
                    problem?.let { Text(it, Modifier.fillMaxWidth(), color = Danger, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center) }
                    BigButton("Add cost", {
                        problem = when {
                            cents == null -> "Enter an amount first."
                            what.isBlank() -> "Say what it was for."
                            split.isEmpty() -> "Pick at least one person to split it."
                            else -> null
                        }
                        if (problem == null && cents != null) app.addCost(trip, what.trim(), cents, payer, split.map { it.id }) { nav.popBackStack() }
                    }, busy = app.busy)
                }
            }
        }
        TopButtons("Add a cost") { RoundButton(Icons.Rounded.Close, "Close", { nav.popBackStack() }) }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun Picker(people: List<Friend>, on: (Friend) -> Boolean, note: (Friend) -> String?, tap: (Friend) -> Unit) {
    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        people.forEach { friend ->
            val chosen = on(friend)
            Column(
                Modifier.width(66.dp).clip(RoundedCornerShape(16.dp)).toggleable(chosen, role = Role.Checkbox) { tap(friend) }.padding(vertical = 4.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Box(Modifier.size(56.dp).then(if (chosen) Modifier.border(3.dp, Lagoon, CircleShape) else Modifier), contentAlignment = Alignment.Center) {
                    Avatar(friend, 46.dp, Modifier.alpha(if (chosen) 1f else 0.55f))
                }
                Text(friend.name, Modifier.padding(top = 4.dp), fontSize = 14.sp, fontWeight = if (chosen) FontWeight.SemiBold else FontWeight.Medium, color = Ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
                note(friend)?.let { Text(it, fontSize = 13.sp, color = Muted, maxLines = 1) }
            }
        }
    }
}

@Composable
fun SettleScreen(app: AppViewModel, nav: NavHostController, trip: Trip) {
    val me = trip.me(app.userId) ?: return
    val friends = trip.friends(app.userId)
    val sums = app.sums[trip.id] ?: TripSums()
    StatusBar(darkIcons = true)
    Box(Modifier.fillMaxSize().background(Mist)) {
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).statusBarsPadding().navigationBarsPadding().padding(start = 16.dp, end = 16.dp, top = 76.dp, bottom = 24.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Column(Modifier.padding(horizontal = 4.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text("Settle up", style = Heading)
                Text("Pay each other however you like, then tick it off here. Bunchaway doesn't move any money.", style = Body)
            }
            sums.settlements.forEach { payment ->
                val from = friends.of(payment.from)
                val to = friends.of(payment.to)
                Panel {
                    Row(Modifier.padding(horizontal = 18.dp, vertical = 16.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            Avatar(from, 42.dp)
                            Icon(Icons.AutoMirrored.Rounded.ArrowForward, null, Modifier.size(18.dp), tint = Muted)
                            Avatar(to, 42.dp)
                        }
                        Column(Modifier.weight(1f)) {
                            Text(money(payment.amountCents, trip.currency), style = Title.copy(fontSize = 22.sp, lineHeight = 27.sp))
                            Text(paymentWords(from, to), style = Small)
                        }
                        RoundButton(Icons.Rounded.Check, "Mark ${from.name} to ${to.name} as paid", { app.markPaid(trip, payment, me) }, tint = true)
                    }
                }
            }
            if (sums.settlements.isEmpty()) Surface(Modifier.fillMaxWidth().height(320.dp), shape = RoundedCornerShape(36.dp)) {
                Box {
                    CoverImage(Cover.of(trip.cover).image, Modifier.fillMaxSize())
                    Box(Modifier.fillMaxSize().scrim())
                    Column(Modifier.align(Alignment.BottomStart).padding(24.dp)) {
                        Text("All settled up", fontSize = 32.sp, lineHeight = 37.sp, fontWeight = FontWeight.Bold, color = Color.White)
                        Text("Nobody owes anybody anything.", fontSize = 17.sp, color = Color.White)
                    }
                }
            }
            if (trip.payments.isNotEmpty()) Panel {
                Column(Modifier.padding(start = 18.dp, end = 8.dp, top = 16.dp, bottom = 8.dp)) {
                    Text("Paid", style = Title)
                    trip.payments.sortedByDescending { it.createdAt }.forEach { payment ->
                        val canUndo = me.role == "organizer" || me.id in listOf(payment.from, payment.to, payment.recordedBy)
                        Row(Modifier.heightIn(min = 56.dp), verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f)) {
                                Text(money(payment.amountCents, trip.currency), style = RowTitle)
                                Text("${friends.of(payment.from).name} to ${friends.of(payment.to).name.let { if (it == "You") "you" else it }}", style = Small)
                            }
                            if (canUndo) TextButton({ app.undoPayment(trip, payment.id) }) { Text("Undo") }
                        }
                    }
                }
            }
        }
        TopButtons { RoundButton(Icons.AutoMirrored.Rounded.ArrowBack, "Back to costs", { nav.popBackStack() }) }
    }
}

private fun paymentWords(from: Friend, to: Friend): String =
    if (from.isMe) "You pay ${to.name}" else "${from.name} pays ${if (to.isMe) "you" else to.name}"
