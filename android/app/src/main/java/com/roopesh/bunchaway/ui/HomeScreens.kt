package com.roopesh.bunchaway.ui

import android.content.Intent
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.Remove
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.navigation.NavHostController
import com.roopesh.bunchaway.AppViewModel
import com.roopesh.bunchaway.BuildConfig
import com.roopesh.bunchaway.R
import com.roopesh.bunchaway.data.Member
import com.roopesh.bunchaway.data.Trip
import com.roopesh.bunchaway.data.TripPreview
import com.roopesh.bunchaway.data.dateRange
import com.roopesh.bunchaway.data.plural

@Composable
fun Welcome(app: AppViewModel) {
    val context = LocalContext.current
    var askForCode by rememberSaveable { mutableStateOf(false) }
    StatusBar(darkIcons = false)
    Box(Modifier.fillMaxSize()) {
        CoverImage(Cover.Mountains.image, Modifier.fillMaxSize())
        Box(Modifier.fillMaxSize().scrim(0.4f, 0.8f))
        Column(
            Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(horizontal = 20.dp, vertical = 24.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text("Get everyone on the same trip", style = Display, color = Color.White)
            Text(
                "Agree on dates, pick a place and split the costs with your friends.",
                Modifier.padding(bottom = 14.dp), fontSize = 18.sp, lineHeight = 25.sp, color = Color.White,
            )
            BigButton("Continue with Google", { app.signIn(context) }, color = Color.White, textColor = Ink, busy = app.busy, logo = R.drawable.google_g)
            BigButton(
                app.pendingCode?.let { "Invite code $it saved" } ?: "I have an invite code",
                { askForCode = true }, color = Color.White.copy(alpha = 0.22f),
            )
            if (BuildConfig.DEBUG) TextButton(app::signInForTesting, Modifier.align(Alignment.CenterHorizontally)) {
                Text("Test sign-in (debug builds only)", color = Color.White)
            }
        }
    }
    if (askForCode) {
        var code by remember { mutableStateOf(app.pendingCode.orEmpty()) }
        AlertDialog(
            onDismissRequest = { askForCode = false },
            title = { Text("Your invite code") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                    Text("Type the 6 characters your friend sent you. You'll see the trip as soon as you sign in.")
                    OutlinedTextField(code, { code = cleanCode(it) }, Modifier.fillMaxWidth(), singleLine = true, label = { Text("Code") })
                }
            },
            confirmButton = {
                TextButton({ app.pendingCode = code.takeIf { it.length == 6 }; askForCode = false }) { Text("Save") }
            },
            dismissButton = { TextButton({ askForCode = false }) { Text("Cancel") } },
        )
    }
}

private fun cleanCode(text: String) = text.uppercase().filter { it in 'A'..'Z' || it in '0'..'9' }.take(6)

fun Trip.subtitle(): String = listOfNotNull(
    start?.let { dateRange(it, nights) } ?: "${plural(nights, "night")}, dates not set",
    place?.name,
).joinToString(", ")

@Composable
fun TripsScreen(app: AppViewModel, nav: NavHostController) {
    KeepFresh(app)
    StatusBar(darkIcons = false)
    val trips = app.trips
    Box(Modifier.fillMaxSize()) {
        CoverImage(Cover.of(trips?.firstOrNull()?.cover ?: "lake").soft, Modifier.fillMaxSize())
        Box(Modifier.fillMaxSize().background(Color(0xFF06263A).copy(alpha = 0.32f)))
        Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding()) {
            Row(Modifier.padding(start = 20.dp, end = 16.dp, top = 8.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("Trips", Modifier.weight(1f), style = Heading, color = Color.White)
                RoundButton(Icons.Rounded.Person, "Your account", { nav.navigate("account") })
                RoundButton(Icons.Rounded.Add, "Start a trip", { nav.navigate("create") })
            }
            Box(Modifier.weight(1f).fillMaxWidth().padding(vertical = 18.dp)) {
                when {
                    trips == null -> Loading(app, Color.White)
                    trips.isEmpty() -> Column(Modifier.align(Alignment.Center).padding(32.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text("Where to first?", style = Heading, color = Color.White, textAlign = TextAlign.Center)
                        Text("Start a trip and invite your friends, or join one with a code.", fontSize = 17.sp, lineHeight = 24.sp, color = Color.White, textAlign = TextAlign.Center)
                        BigButton("Start a trip", { nav.navigate("create") }, Modifier.padding(top = 12.dp))
                    }
                    else -> LazyRow(contentPadding = PaddingValues(horizontal = 20.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                        items(trips, key = { it.id }) { trip ->
                            TripCard(app, trip, Modifier.fillParentMaxWidth(if (trips.size > 1) 0.88f else 1f)) { nav.navigate("trip/${trip.id}") }
                        }
                    }
                }
            }
            Surface({ nav.navigate("join") }, Modifier.align(Alignment.CenterHorizontally).padding(bottom = 16.dp).heightIn(min = 52.dp), shape = RoundedCornerShape(26.dp), color = Color.White.copy(alpha = 0.88f)) {
                Text("Join with a code", Modifier.padding(horizontal = 26.dp, vertical = 15.dp), style = RowTitle)
            }
        }
    }
}

@Composable
private fun TripCard(app: AppViewModel, trip: Trip, modifier: Modifier, onClick: () -> Unit) {
    val friends = trip.friends(app.userId)
    val people = trip.people
    Surface(onClick, modifier.fillMaxSize(), shape = RoundedCornerShape(40.dp), shadowElevation = 12.dp) {
        Box {
            CoverImage(Cover.of(trip.cover).image, Modifier.fillMaxSize())
            Box(Modifier.fillMaxSize().scrim())
            Column(Modifier.align(Alignment.BottomStart).padding(24.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(trip.name, fontSize = 38.sp, lineHeight = 42.sp, fontWeight = FontWeight.Bold, letterSpacing = (-1).sp, color = Color.White)
                Text(trip.subtitle(), fontSize = 17.sp, lineHeight = 23.sp, color = Color.White)
                Row(Modifier.padding(top = 12.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Avatars(people.map(friends::of), 38.dp, most = 4)
                    Text(if (people.size == 1) "Just you so far" else "${people.size} people", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Color.White)
                }
            }
        }
    }
}

/** Starts a trip, or edits [trip]. */
@Composable
fun TripFormScreen(app: AppViewModel, nav: NavHostController, trip: Trip?) {
    var name by rememberSaveable { mutableStateOf(trip?.name.orEmpty()) }
    var cover by rememberSaveable { mutableStateOf(trip?.cover ?: Cover.Beach.key) }
    var nights by rememberSaveable { mutableIntStateOf(trip?.nights ?: 3) }
    var missing by remember { mutableStateOf(false) }
    StatusBar(darkIcons = false)
    Box(Modifier.fillMaxSize()) {
        CoverImage(Cover.of(cover).image, Modifier.fillMaxSize())
        Box(Modifier.fillMaxSize().background(Color(0xFF061E30).copy(alpha = 0.28f)))
        Column(Modifier.fillMaxSize().statusBarsPadding().imePadding().navigationBarsPadding().verticalScroll(rememberScrollState())) {
            Column(Modifier.fillMaxWidth().padding(start = 24.dp, end = 24.dp, top = 88.dp, bottom = 40.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("Name your trip", style = RowTitle, color = Color.White)
                BasicTextField(
                    name, { name = it.take(40); missing = false },
                    Modifier.fillMaxWidth().semantics { contentDescription = "Trip name" },
                    textStyle = Heading.copy(color = Color.White, textAlign = TextAlign.Center),
                    cursorBrush = SolidColor(Color.White),
                    keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Sentences),
                    decorationBox = { field ->
                        Box(
                            Modifier.clip(RoundedCornerShape(24.dp)).background(Color(0xFF0A1C2C).copy(alpha = 0.36f))
                                .border(1.dp, Color.White.copy(alpha = 0.4f), RoundedCornerShape(24.dp)).padding(horizontal = 14.dp, vertical = 16.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            if (name.isEmpty()) Text("Beach week", style = Heading, color = Color.White.copy(alpha = 0.75f))
                            field()
                        }
                    },
                )
                if (missing) Surface(shape = RoundedCornerShape(18.dp), color = Color.White) {
                    Text("Give your trip a name first", Modifier.padding(horizontal = 16.dp, vertical = 8.dp), color = Danger, fontWeight = FontWeight.SemiBold)
                }
            }
            Spacer(Modifier.weight(1f))
            Surface(Modifier.padding(10.dp), shape = RoundedCornerShape(38.dp), color = Color.White.copy(alpha = 0.94f)) {
                Column(Modifier.padding(vertical = 22.dp), verticalArrangement = Arrangement.spacedBy(20.dp)) {
                    Text("Cover", Modifier.padding(horizontal = 20.dp), style = RowTitle)
                    LazyRow(contentPadding = PaddingValues(horizontal = 20.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        items(Cover.entries) { option ->
                            val on = option.key == cover
                            Column(
                                Modifier.clip(RoundedCornerShape(22.dp)).selectable(on, role = Role.RadioButton) { cover = option.key },
                                horizontalAlignment = Alignment.CenterHorizontally,
                            ) {
                                CoverImage(
                                    option.image,
                                    Modifier.size(76.dp, 94.dp)
                                        .then(if (on) Modifier.border(3.dp, Lagoon, RoundedCornerShape(22.dp)).padding(5.dp) else Modifier.padding(3.dp))
                                        .clip(RoundedCornerShape(18.dp)),
                                )
                                Text(option.label, Modifier.padding(6.dp), fontSize = 13.sp, color = Ink)
                            }
                        }
                    }
                    Row(Modifier.padding(horizontal = 20.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text("Nights", Modifier.weight(1f), style = RowTitle)
                        Row(Modifier.clip(RoundedCornerShape(24.dp)).background(Ink.copy(alpha = 0.08f)), verticalAlignment = Alignment.CenterVertically) {
                            IconButton({ nights = (nights - 1).coerceAtLeast(1) }) { Icon(Icons.Rounded.Remove, "One night fewer") }
                            Text("$nights", Modifier.width(34.dp), style = Title, textAlign = TextAlign.Center)
                            IconButton({ nights = (nights + 1).coerceAtMost(30) }) { Icon(Icons.Rounded.Add, "One night more") }
                        }
                    }
                    BigButton(if (trip == null) "Create trip" else "Save changes", {
                        when {
                            name.isBlank() -> missing = true
                            trip == null -> app.createTrip(name.trim(), cover, nights) { id ->
                                nav.navigate("trip/$id") { popUpTo("trips") }
                                nav.navigate("people/$id")
                            }
                            else -> app.editTrip(trip, name.trim(), cover, nights) { nav.popBackStack() }
                        }
                    }, Modifier.padding(horizontal = 20.dp), busy = app.busy)
                }
            }
        }
        TopButtons { RoundButton(Icons.Rounded.Close, "Close", { nav.popBackStack() }) }
    }
}

@Composable
fun JoinScreen(app: AppViewModel, nav: NavHostController) {
    var code by rememberSaveable { mutableStateOf("") }
    var found by remember { mutableStateOf<TripPreview?>(null) }
    var checked by remember { mutableStateOf("") }
    LaunchedEffect(app.pendingCode) { app.pendingCode?.let { code = cleanCode(it); app.pendingCode = null } }
    LaunchedEffect(code, app.busy) {
        if (code.length < 6) {
            found = null
            checked = ""
        } else if (checked != code && !app.busy) {
            val asked = code
            checked = asked
            app.preview(asked) { if (code == asked) found = it }
        }
    }
    StatusBar(darkIcons = false)
    Box(Modifier.fillMaxSize()) {
        CoverImage(Cover.of(found?.cover ?: "camping").soft, Modifier.fillMaxSize())
        Box(Modifier.fillMaxSize().background(Color(0xFF06263A).copy(alpha = 0.52f)))
        Column(
            Modifier.fillMaxSize().statusBarsPadding().imePadding().navigationBarsPadding().verticalScroll(rememberScrollState()).padding(start = 20.dp, end = 20.dp, top = 76.dp, bottom = 20.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp),
        ) {
            Text("Got a code?", style = Heading, color = Color.White)
            Text("Type the 6 characters your friend sent you.", fontSize = 17.sp, lineHeight = 23.sp, color = Color.White)
            BasicTextField(
                code, { code = cleanCode(it) },
                Modifier.fillMaxWidth().semantics { contentDescription = "Invite code" },
                singleLine = true,
                textStyle = Heading.copy(fontSize = 38.sp, letterSpacing = 8.sp, textAlign = TextAlign.Center),
                cursorBrush = SolidColor(Lagoon),
                keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Characters, autoCorrectEnabled = false),
                decorationBox = { field ->
                    Box(Modifier.clip(RoundedCornerShape(28.dp)).background(Color.White.copy(alpha = 0.94f)).padding(vertical = 20.dp), contentAlignment = Alignment.Center) {
                        if (code.isEmpty()) Text("ABC234", style = Heading.copy(fontSize = 38.sp, letterSpacing = 8.sp), color = Muted.copy(alpha = 0.45f))
                        field()
                    }
                },
            )
            val trip = found
            if (trip != null) {
                Surface(Modifier.fillMaxWidth().height(260.dp), shape = RoundedCornerShape(36.dp), shadowElevation = 12.dp) {
                    Box {
                        CoverImage(Cover.of(trip.cover).image, Modifier.fillMaxSize())
                        Box(Modifier.fillMaxSize().scrim())
                        Column(Modifier.align(Alignment.BottomStart).padding(22.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Text(trip.name, fontSize = 30.sp, lineHeight = 35.sp, fontWeight = FontWeight.Bold, color = Color.White)
                            Text(alreadyIn(trip.memberNames), fontSize = 15.sp, lineHeight = 20.sp, color = Color.White)
                        }
                    }
                }
                BigButton("Join trip", { app.join(code) { id -> nav.navigate("trip/$id") { popUpTo("trips") } } }, busy = app.busy)
            } else if (code.length == 6) {
                if (app.busy) CircularProgressIndicator(Modifier.align(Alignment.CenterHorizontally), color = Color.White)
                else if (checked == code) Text("That code doesn't match a trip. Check it with your friend.", color = Color.White, style = RowTitle)
            }
        }
        TopButtons { RoundButton(Icons.Rounded.Close, "Close", { nav.popBackStack() }) }
    }
}

fun alreadyIn(names: List<String>): String = when {
    names.isEmpty() -> ""
    names.size == 1 -> "${names[0]} is already in"
    names.size <= 4 -> names.dropLast(1).joinToString(", ") + " and ${names.last()} are already in"
    else -> names.take(3).joinToString(", ") + " and ${names.size - 3} more are already in"
}

@Composable
fun PeopleScreen(app: AppViewModel, nav: NavHostController, trip: Trip) {
    val context = LocalContext.current
    val friends = trip.friends(app.userId)
    val people = trip.people
    val iOrganize = trip.organizer?.userId == app.userId
    var reporting by remember { mutableStateOf<Member?>(null) }
    var blocking by remember { mutableStateOf<Member?>(null) }
    var removing by remember { mutableStateOf<Member?>(null) }
    StatusBar(darkIcons = false)
    Box(Modifier.fillMaxSize()) {
        CoverImage(Cover.of(trip.cover).soft, Modifier.fillMaxSize())
        Box(Modifier.fillMaxSize().background(Color(0xFF06263A).copy(alpha = 0.5f)))
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).statusBarsPadding().navigationBarsPadding().padding(start = 20.dp, end = 20.dp, top = 76.dp, bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(20.dp),
        ) {
            Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
                Text("Invite code for ${trip.name}", fontSize = 17.sp, color = Color.White, textAlign = TextAlign.Center)
                Text(trip.inviteCode, fontSize = 48.sp, lineHeight = 60.sp, fontWeight = FontWeight.Bold, letterSpacing = 7.sp, color = Color.White)
            }
            BigButton("Share invite", {
                val text = "Join my trip \"${trip.name}\" on Bunchaway. Get the app, tap \"I have an invite code\" and enter ${trip.inviteCode}."
                context.startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text), null))
            }, color = Color.White, textColor = Ink)
            Panel {
                Column(Modifier.padding(start = 18.dp, end = 8.dp, top = 18.dp, bottom = 8.dp)) {
                    Text(if (people.size == 1) "Just you so far" else "${people.size} people", style = Title)
                    people.forEach { member ->
                        val friend = friends.of(member)
                        val isBlocked = member.userId in app.blocked
                        Row(Modifier.heightIn(min = 66.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                            Avatar(friend, 46.dp)
                            Column(Modifier.weight(1f)) {
                                Text(friend.name, style = RowTitle, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                Text(if (isBlocked) "Blocked" else if (member.role == "organizer") "Organizer, sets the dates and place" else "Joined", style = Small)
                            }
                            if (!friend.isMe) {
                                var open by remember { mutableStateOf(false) }
                                Box {
                                    IconButton({ open = true }) { Icon(Icons.Rounded.MoreHoriz, "More options for ${friend.name}") }
                                    DropdownMenu(open, { open = false }) {
                                        DropdownMenuItem({ Text("Report ${friend.name}") }, { open = false; reporting = member })
                                        if (isBlocked) DropdownMenuItem({ Text("Unblock ${friend.name}") }, { open = false; member.userId?.let(app::unblock) })
                                        else DropdownMenuItem({ Text("Block ${friend.name}", color = Danger) }, { open = false; blocking = member })
                                        if (iOrganize) DropdownMenuItem({ Text("Remove from trip", color = Danger) }, { open = false; removing = member })
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        TopButtons { RoundButton(Icons.AutoMirrored.Rounded.ArrowBack, "Back to trip", { nav.popBackStack() }) }
    }
    reporting?.let { member ->
        var reason by remember { mutableStateOf("") }
        AlertDialog(
            onDismissRequest = { reporting = null },
            title = { Text("Report ${member.name}") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                    Text("Reports go to the Bunchaway team. ${member.name} isn't told.")
                    OutlinedTextField(reason, { reason = it.take(1000) }, Modifier.fillMaxWidth(), label = { Text("What happened?") }, minLines = 3)
                }
            },
            confirmButton = { TextButton({ app.report(trip, member, reason.trim()); reporting = null }, enabled = reason.isNotBlank()) { Text("Send report") } },
            dismissButton = { TextButton({ reporting = null }) { Text("Cancel") } },
        )
    }
    blocking?.let { member ->
        Confirm("Block ${member.name}?", "You won't see the places they suggest, and they can't join trips you organize. They aren't told.", "Block", { blocking = null }) { app.block(member) }
    }
    removing?.let { member ->
        Confirm("Remove ${member.name}?", "They lose access to this trip and can't rejoin with the code. Costs they're part of stay in the sums.", "Remove", { removing = null }) { app.removeMember(trip, member) }
    }
}

@Composable
fun AccountScreen(app: AppViewModel, nav: NavHostController) {
    var name by remember(app.name) { mutableStateOf(app.name) }
    var deleting by remember { mutableStateOf(false) }
    val blockedPeople = app.trips.orEmpty().flatMap { it.everyone }.filter { it.userId in app.blocked }.distinctBy { it.userId }
    StatusBar(darkIcons = true)
    Box(Modifier.fillMaxSize().background(Mist)) {
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).statusBarsPadding().navigationBarsPadding().imePadding().padding(start = 20.dp, end = 20.dp, top = 76.dp, bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Text("Your account", style = Heading)
            Panel {
                Column(Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                    OutlinedTextField(name, { name = it.take(40) }, Modifier.fillMaxWidth(), singleLine = true, label = { Text("Name your friends see") })
                    if (name.isNotBlank() && name.trim() != app.name) BigButton("Save name", { app.rename(name.trim()) }, busy = app.busy)
                }
            }
            if (blockedPeople.isNotEmpty()) Panel {
                Column(Modifier.padding(18.dp)) {
                    Text("Blocked people", style = Title)
                    blockedPeople.forEach { person ->
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(person.name, Modifier.weight(1f), style = RowTitle)
                            TextButton({ person.userId?.let(app::unblock) }) { Text("Unblock") }
                        }
                    }
                }
            }
            BigButton("Sign out", app::signOut, color = Color.White, textColor = Ink)
            TextButton({ deleting = true }, Modifier.align(Alignment.CenterHorizontally)) { Text("Delete account", color = Danger) }
        }
        TopButtons { RoundButton(Icons.AutoMirrored.Rounded.ArrowBack, "Back to trips", { nav.popBackStack() }) }
    }
    if (deleting) Confirm(
        "Delete your account?",
        "Your name, votes and free days are deleted right away and can't be brought back. Costs you're part of stay, under \"Former member\", so your friends' sums still add up.",
        "Delete account", { deleting = false }, app::deleteAccount,
    )
}
