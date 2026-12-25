package com.roopesh.bunchaway

import android.content.Context
import android.util.Log
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.roopesh.bunchaway.data.Api
import com.roopesh.bunchaway.data.AuthService
import com.roopesh.bunchaway.data.Backend
import com.roopesh.bunchaway.data.Demo
import com.roopesh.bunchaway.data.FreeDay
import com.roopesh.bunchaway.data.FriendlyException
import com.roopesh.bunchaway.data.Member
import com.roopesh.bunchaway.data.Place
import com.roopesh.bunchaway.data.Settlement
import com.roopesh.bunchaway.data.Trip
import com.roopesh.bunchaway.data.TripPreview
import com.roopesh.bunchaway.data.TripSums
import com.roopesh.bunchaway.data.Vote
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.auth.status.SessionStatus
import io.github.jan.supabase.exceptions.HttpRequestException
import io.github.jan.supabase.exceptions.RestException
import java.io.IOException
import java.time.LocalDate
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

enum class Access { Loading, SignedOut, SignedIn }

class AppViewModel : ViewModel() {
    var access by mutableStateOf(Access.Loading)
        private set
    var userId by mutableStateOf<String?>(null)
        private set
    var name by mutableStateOf("")
        private set

    /** Null until the first load. */
    var trips by mutableStateOf<List<Trip>?>(null)
        private set
    val sums = mutableStateMapOf<String, TripSums>()
    var blocked by mutableStateOf<Set<String>>(emptySet())
        private set

    /** A short message at the top of the screen. */
    var notice by mutableStateOf<String?>(null)
    var loadFailed by mutableStateOf(false)
        private set
    var busy by mutableStateOf(false)
        private set

    /** A code from an invite link or typed before signing in. */
    var pendingCode by mutableStateOf<String?>(null)

    // A reload that started before a change was made would undo it on screen, so it's dropped.
    private var changes = 0
    private var saving = 0
    private var isDemo = false

    init {
        if (!Backend.isConfigured) {
            access = Access.SignedOut
        } else {
            viewModelScope.launch {
                Backend.client.auth.sessionStatus.collect { status ->
                    if (isDemo) return@collect
                    when (status) {
                        is SessionStatus.Authenticated -> {
                            val id = Backend.userId
                            if (id != userId) clear()
                            userId = id
                            access = Access.SignedIn
                            if (trips == null) refresh()
                        }
                        is SessionStatus.NotAuthenticated -> {
                            clear()
                            access = Access.SignedOut
                        }
                        // Offline with a saved sign-in: stay in, and let the next request try again.
                        is SessionStatus.RefreshFailure -> if (access == Access.Loading) access = Access.SignedIn
                        SessionStatus.Initializing -> Unit
                    }
                }
            }
        }
    }

    /** Shows the sample trip, opened on [screen]. Debug builds only. */
    var demoScreen by mutableStateOf<String?>(null)
        private set

    fun showDemo(screen: String) {
        isDemo = true
        userId = Demo.USER
        name = "Ana"
        trips = listOf(Demo.trip)
        sums[Demo.trip.id] = Demo.sums
        demoScreen = screen
        access = Access.SignedIn
    }

    private fun clear() {
        userId = null
        name = ""
        trips = null
        sums.clear()
        blocked = emptySet()
        loadFailed = false
    }

    fun trip(id: String): Trip? = trips?.firstOrNull { it.id == id }

    // Signing in and out

    fun signIn(activity: Context) = work { AuthService.signInWithGoogle(activity) }
    fun signInForTesting() = work { AuthService.signInForTesting() }
    fun signOut() = work { AuthService.signOut() }
    fun deleteAccount() = work { Api.deleteAccount() }

    // Loading

    suspend fun refresh(openTrip: String? = null) {
        if (isDemo) return
        val before = changes
        try {
            val loaded = Api.trips()
            val worked = openTrip?.takeIf { id -> loaded.any { it.id == id } }?.let { Api.sums(it) }
            if (name.isEmpty()) {
                userId?.let { name = Api.profile(it).displayName }
                blocked = Api.blocked()
            }
            if (before == changes && saving == 0) {
                trips = loaded
                if (openTrip != null && worked != null) sums[openTrip] = worked
            }
            loadFailed = false
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            Log.w("Bunchaway", "Refresh failed", e)
            loadFailed = true
        }
    }

    fun retry() {
        viewModelScope.launch { refresh() }
    }

    // Trips

    fun createTrip(name: String, cover: String, nights: Int, done: (String) -> Unit) = work {
        val id = Api.createTrip(name, cover, nights).id
        refresh(id)
        done(id)
    }

    fun editTrip(trip: Trip, name: String, cover: String, nights: Int, done: () -> Unit) = work {
        Api.editTrip(trip.id, name, cover, nights)
        refresh(trip.id)
        done()
    }

    fun preview(code: String, done: (TripPreview?) -> Unit) = work { done(Api.preview(code)) }

    fun join(code: String, done: (String) -> Unit) = work {
        val id = Api.join(code).id
        pendingCode = null
        refresh(id)
        done(id)
        notice = "You're in"
    }

    fun leave(trip: Trip, done: () -> Unit) = work {
        Api.leave(trip.id)
        done()
        refresh()
    }

    fun deleteTrip(trip: Trip, done: () -> Unit) = work {
        Api.deleteTrip(trip.id)
        done()
        refresh()
    }

    // Dates

    fun toggleDay(trip: Trip, me: Member, day: LocalDate) {
        val free = !me.isFree(day)
        val days = if (free) me.freeDays + FreeDay("$day") else me.freeDays.filterNot { it.day == "$day" }
        change(trip.id, { t -> t.copy(everyone = t.everyone.map { if (it.id == me.id) it.copy(freeDays = days) else it }) }) {
            Api.setFree(trip.id, me.id, "$day", free)
        }
    }

    fun setStart(trip: Trip, day: LocalDate?) =
        change(trip.id, { it.copy(startDate = day?.toString()) }) { Api.setStart(trip.id, day?.toString()) }

    // Places

    fun addPlace(trip: Trip, name: String) = change(trip.id) { Api.addPlace(trip.id, name) }

    fun deletePlace(trip: Trip, place: Place) =
        change(trip.id, { t -> t.copy(places = t.places - place, placeId = t.placeId.takeIf { it != place.id }) }) { Api.deletePlace(place.id) }

    fun toggleVote(trip: Trip, place: Place, me: Member) {
        val on = place.votes.none { it.memberId == me.id }
        val votes = if (on) place.votes + Vote(me.id) else place.votes.filterNot { it.memberId == me.id }
        change(trip.id, { t -> t.copy(places = t.places.map { if (it.id == place.id) it.copy(votes = votes) else it }) }) {
            Api.setVote(trip.id, place.id, me.id, on)
        }
    }

    fun setPlace(trip: Trip, place: Place?) =
        change(trip.id, { it.copy(placeId = place?.id) }) { Api.setPlace(trip.id, place?.id) }

    // Costs

    fun addCost(trip: Trip, what: String, cents: Long, paidBy: String, split: List<String>, done: () -> Unit) = work {
        Api.addCost(trip.id, what, cents, paidBy, split)
        refresh(trip.id)
        done()
        notice = "Cost added"
    }

    fun deleteCost(trip: Trip, costId: String) = change(trip.id) { Api.deleteCost(costId) }
    fun markPaid(trip: Trip, payment: Settlement, me: Member) = change(trip.id) { Api.addPayment(trip.id, payment, me.id) }
    fun undoPayment(trip: Trip, paymentId: String) = change(trip.id) { Api.deletePayment(paymentId) }

    // People

    fun rename(newName: String) = work {
        val id = userId ?: return@work
        Api.rename(id, newName)
        name = newName
        refresh()
        notice = "Name saved"
    }

    fun removeMember(trip: Trip, member: Member) = change(trip.id) {
        Api.removeMember(member.id)
        notice = "${member.name} was removed"
    }

    fun block(member: Member) = work {
        val id = member.userId ?: return@work
        Api.block(id)
        blocked = blocked + id
        notice = "${member.name} is blocked"
    }

    fun unblock(blockedId: String) = work {
        Api.unblock(blockedId)
        blocked = blocked - blockedId
    }

    fun report(trip: Trip, member: Member, reason: String) = work {
        Api.report(member.userId ?: return@work, trip.id, reason)
        notice = "Report sent"
    }

    // Plumbing

    /** One thing at a time, with the button waiting for it. */
    private fun work(block: suspend () -> Unit) {
        if (busy || isDemo) return
        busy = true
        viewModelScope.launch {
            try {
                block()
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                Log.w("Bunchaway", "Request failed", e)
                notice = explain(e)
            } finally {
                busy = false
            }
        }
    }

    /** Shows [preview] at once, saves in the background, then loads what the server has. */
    private fun change(tripId: String, preview: (Trip) -> Trip = { it }, save: suspend () -> Unit) {
        trips = trips?.map { if (it.id == tripId) preview(it) else it }
        if (isDemo) return
        changes++
        saving++
        viewModelScope.launch {
            try {
                save()
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                Log.w("Bunchaway", "Save failed", e)
                notice = explain(e)
            } finally {
                saving--
            }
            if (saving == 0) refresh(tripId)
        }
    }

    private fun explain(e: Exception): String {
        val text = e.message.orEmpty()
        return when {
            e is FriendlyException -> text
            "invalid_code" in text -> "That code doesn't match a trip. Check it with your friend."
            "trip_full" in text -> "That trip is full. Trips hold up to 50 people."
            "too_many_places" in text -> "This trip already has 50 places. Remove one first."
            "not_in_trip" in text -> "Someone in that split just left the trip. Check who's in and try again."
            "not_a_member" in text || "not_allowed" in text -> "You can't do that on this trip anymore."
            e is HttpRequestException || e is IOException -> "You're offline. Check your connection and try again."
            e is RestException -> "That didn't save. Try again."
            else -> "Something went wrong. Try again."
        }
    }
}
