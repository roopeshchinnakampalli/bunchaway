package com.roopesh.bunchaway.ui

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import androidx.navigation.NavBackStackEntry
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import com.roopesh.bunchaway.Access
import com.roopesh.bunchaway.AppViewModel
import com.roopesh.bunchaway.data.Trip
import kotlinx.coroutines.delay

@Composable
fun BunchawayApp(app: AppViewModel) {
    Box(Modifier.fillMaxSize().background(Mist)) {
        when (app.access) {
            Access.Loading -> CircularProgressIndicator(Modifier.align(Alignment.Center))
            Access.SignedOut -> Welcome(app)
            Access.SignedIn -> Screens(app)
        }
        Notice(app)
    }
}

@Composable
private fun Screens(app: AppViewModel) {
    val nav = rememberNavController()
    LaunchedEffect(app.pendingCode) {
        if (app.pendingCode != null) nav.navigate("join") { launchSingleTop = true }
    }

    // For checking one screen at a time with the sample trip
    LaunchedEffect(app.demoScreen) {
        when (val screen = app.demoScreen) {
            null, "trips" -> Unit
            "create", "join", "account" -> nav.navigate(screen)
            "people", "settle", "cost" -> nav.navigate("$screen/demo")
            else -> nav.navigate("trip/demo")
        }
    }

    NavHost(nav, startDestination = "trips") {
        composable("trips") { TripsScreen(app, nav) }
        composable("account") { AccountScreen(app, nav) }
        composable("join") { JoinScreen(app, nav) }
        composable("create") { TripFormScreen(app, nav, null) }
        composable("edit/{id}") { WithTrip(app, nav, it) { trip -> TripFormScreen(app, nav, trip) } }
        composable("trip/{id}") { WithTrip(app, nav, it) { trip -> TripScreen(app, nav, trip) } }
        composable("people/{id}") { WithTrip(app, nav, it) { trip -> PeopleScreen(app, nav, trip) } }
        composable("cost/{id}") { WithTrip(app, nav, it) { trip -> AddCostScreen(app, nav, trip) } }
        composable("settle/{id}") { WithTrip(app, nav, it) { trip -> SettleScreen(app, nav, trip) } }
    }
}

/** Shows a screen about one trip and keeps it up to date while it's open. Goes back if the trip is gone. */
@Composable
private fun WithTrip(app: AppViewModel, nav: NavHostController, entry: NavBackStackEntry, content: @Composable (Trip) -> Unit) {
    val id = entry.arguments?.getString("id").orEmpty()
    KeepFresh(app, id)
    val trip = app.trip(id)
    if (trip != null) {
        content(trip)
    } else if (app.trips != null) {
        LaunchedEffect(Unit) { nav.popBackStack("trips", inclusive = false) }
    } else {
        Loading(app)
    }
}

/** Reloads when the screen appears and every 15 seconds while the person is looking at it. */
@Composable
fun KeepFresh(app: AppViewModel, tripId: String? = null) {
    val owner = LocalLifecycleOwner.current
    LaunchedEffect(tripId, owner) {
        owner.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            while (true) {
                app.refresh(tripId)
                delay(15_000)
            }
        }
    }
}

@Composable
fun Loading(app: AppViewModel, color: Color = Lagoon) {
    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
        if (app.loadFailed) SmallButton("Couldn't load your trips. Try again", app::retry) else CircularProgressIndicator(color = color)
    }
}

@Composable
private fun Notice(app: AppViewModel) {
    var shown by remember { mutableStateOf("") }
    LaunchedEffect(app.notice) {
        val text = app.notice ?: return@LaunchedEffect
        shown = text
        delay(if (text.length > 30) 4_500 else 2_600)
        app.notice = null
    }
    Box(Modifier.fillMaxSize().statusBarsPadding().padding(horizontal = 20.dp, vertical = 8.dp), contentAlignment = Alignment.TopCenter) {
        AnimatedVisibility(app.notice != null, enter = fadeIn(), exit = fadeOut()) {
            Surface(shape = RoundedCornerShape(24.dp), color = Color.White, shadowElevation = 8.dp) {
                Text(shown, Modifier.padding(horizontal = 22.dp, vertical = 13.dp).semantics { liveRegion = LiveRegionMode.Polite }, style = RowTitle)
            }
        }
    }
}
