package com.roopesh.bunchaway.data

import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.postgrest.postgrest
import io.github.jan.supabase.postgrest.query.Columns
import io.github.jan.supabase.postgrest.query.Order
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.add
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonArray

/** Every request the app makes. The database decides what each person may see and change. */
object Api {
    private val db get() = Backend.client.postgrest

    // "places" needs its link named, because a trip also points at the place that was picked.
    private val TRIP = Columns.raw(
        "*,members:trip_members(*,free_days(day)),places!places_trip_id_fkey(*,votes:place_votes(member_id))," +
            "costs(*,shares:cost_shares(member_id,share_cents)),payments(*)",
    )

    suspend fun trips(): List<Trip> =
        db.from("trips").select(TRIP) { order("created_at", Order.ASCENDING) }.decodeList()

    suspend fun sums(tripId: String): TripSums = coroutineScope {
        val trip = buildJsonObject { put("p_trip", tripId) }
        val balances = async { db.rpc("trip_balances", trip).decodeList<Balance>() }
        val settlements = async { db.rpc("trip_settlements", trip).decodeList<Settlement>() }
        val dates = async { db.rpc("trip_best_dates", trip).decodeList<DateOption>() }
        TripSums(balances.await(), settlements.await(), dates.await())
    }

    // Trips

    suspend fun createTrip(name: String, cover: String, nights: Int): Trip =
        db.rpc("create_trip", buildJsonObject {
            put("p_name", name)
            put("p_cover", cover)
            put("p_nights", nights)
        }).decodeAs()

    suspend fun editTrip(tripId: String, name: String, cover: String, nights: Int) = updateTrip(tripId, buildJsonObject {
        put("name", name)
        put("cover", cover)
        put("nights", nights)
    })

    suspend fun setStart(tripId: String, day: String?) =
        updateTrip(tripId, JsonObject(mapOf("start_date" to (day?.let(::JsonPrimitive) ?: JsonNull))))

    suspend fun setPlace(tripId: String, placeId: String?) =
        updateTrip(tripId, JsonObject(mapOf("place_id" to (placeId?.let(::JsonPrimitive) ?: JsonNull))))

    private suspend fun updateTrip(tripId: String, values: JsonObject) {
        db.from("trips").update(values) { filter { eq("id", tripId) } }
    }

    suspend fun deleteTrip(tripId: String) = delete("trips", tripId)

    suspend fun preview(code: String): TripPreview? =
        db.rpc("preview_trip", buildJsonObject { put("p_code", code) }).decodeList<TripPreview>().firstOrNull()

    suspend fun join(code: String): Trip = db.rpc("join_trip", buildJsonObject { put("p_code", code) }).decodeAs()

    suspend fun leave(tripId: String) {
        db.rpc("leave_trip", buildJsonObject { put("p_trip", tripId) })
    }

    suspend fun removeMember(memberId: String) {
        db.rpc("remove_member", buildJsonObject { put("p_member", memberId) })
    }

    // Dates

    suspend fun setFree(tripId: String, memberId: String, day: String, free: Boolean) {
        if (free) {
            db.from("free_days").insert(buildJsonObject {
                put("trip_id", tripId)
                put("member_id", memberId)
                put("day", day)
            })
        } else {
            db.from("free_days").delete { filter { eq("member_id", memberId); eq("day", day) } }
        }
    }

    // Places

    suspend fun addPlace(tripId: String, name: String) {
        db.rpc("add_place", buildJsonObject { put("p_trip", tripId); put("p_name", name) })
    }

    suspend fun deletePlace(placeId: String) = delete("places", placeId)

    suspend fun setVote(tripId: String, placeId: String, memberId: String, on: Boolean) {
        if (on) {
            db.from("place_votes").insert(buildJsonObject {
                put("trip_id", tripId)
                put("place_id", placeId)
                put("member_id", memberId)
            })
        } else {
            db.from("place_votes").delete { filter { eq("place_id", placeId); eq("member_id", memberId) } }
        }
    }

    // Costs

    suspend fun addCost(tripId: String, what: String, cents: Long, paidBy: String, split: List<String>) {
        db.rpc("add_cost", buildJsonObject {
            put("p_trip", tripId)
            put("p_what", what)
            put("p_amount_cents", cents)
            put("p_paid_by", paidBy)
            putJsonArray("p_split") { split.forEach { add(it) } }
        })
    }

    suspend fun deleteCost(costId: String) = delete("costs", costId)

    suspend fun addPayment(tripId: String, payment: Settlement, recordedBy: String) {
        db.from("payments").insert(buildJsonObject {
            put("trip_id", tripId)
            put("from_member", payment.from)
            put("to_member", payment.to)
            put("amount_cents", payment.amountCents)
            put("recorded_by", recordedBy)
        })
    }

    suspend fun deletePayment(paymentId: String) = delete("payments", paymentId)

    // People

    suspend fun profile(userId: String): Profile =
        db.from("profiles").select { filter { eq("id", userId) } }.decodeSingle()

    suspend fun rename(userId: String, name: String) {
        db.from("profiles").update(buildJsonObject { put("display_name", name) }) { filter { eq("id", userId) } }
    }

    suspend fun blocked(): Set<String> =
        db.from("blocks").select(Columns.raw("blocked_id")).decodeList<Block>().map { it.blockedId }.toSet()

    suspend fun block(userId: String) {
        db.from("blocks").insert(buildJsonObject { put("blocked_id", userId) })
    }

    suspend fun unblock(userId: String) {
        db.from("blocks").delete { filter { eq("blocked_id", userId) } }
    }

    suspend fun report(userId: String, tripId: String, reason: String) {
        db.from("reports").insert(buildJsonObject {
            put("reported_id", userId)
            put("trip_id", tripId)
            put("reason", reason)
        })
    }

    suspend fun deleteAccount() {
        db.rpc("delete_my_account")
        Backend.client.auth.clearSession()
    }

    private suspend fun delete(table: String, id: String) {
        db.from(table).delete { filter { eq("id", id) } }
    }
}
