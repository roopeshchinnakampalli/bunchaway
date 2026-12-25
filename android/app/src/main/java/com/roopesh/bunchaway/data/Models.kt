package com.roopesh.bunchaway.data

import java.math.BigDecimal
import java.math.RoundingMode
import java.text.NumberFormat
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Currency
import java.util.Locale
import kotlin.math.abs
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
data class Trip(
    val id: String,
    val name: String,
    val cover: String,
    val nights: Int,
    val currency: String = "USD",
    @SerialName("invite_code") val inviteCode: String,
    @SerialName("start_date") val startDate: String? = null,
    @SerialName("place_id") val placeId: String? = null,
    @SerialName("members") val everyone: List<Member> = emptyList(),
    val places: List<Place> = emptyList(),
    val costs: List<Cost> = emptyList(),
    val payments: List<Payment> = emptyList(),
) {
    /** The people on the trip now, longest-standing first. [everyone] also has those who left. */
    val people: List<Member> get() = everyone.filter { it.leftAt == null }.sortedWith(compareBy({ it.joinedAt }, { it.id }))
    val organizer: Member? get() = people.firstOrNull { it.role == "organizer" }
    val start: LocalDate? get() = startDate?.let(LocalDate::parse)
    val place: Place? get() = places.firstOrNull { it.id == placeId }

    fun me(userId: String?): Member? = people.firstOrNull { it.userId == userId }
    fun member(id: String): Member? = everyone.firstOrNull { it.id == id }
}

@Serializable
data class Member(
    val id: String,
    @SerialName("user_id") val userId: String? = null,
    val name: String,
    val role: String = "member",
    @SerialName("joined_at") val joinedAt: String = "",
    @SerialName("left_at") val leftAt: String? = null,
    @SerialName("free_days") val freeDays: List<FreeDay> = emptyList(),
) {
    fun isFree(day: LocalDate): Boolean = freeDays.any { it.day == day.toString() }
}

@Serializable
data class FreeDay(val day: String)

@Serializable
data class Place(
    val id: String,
    val name: String,
    @SerialName("suggested_by") val suggestedBy: String,
    @SerialName("created_at") val createdAt: String = "",
    val votes: List<Vote> = emptyList(),
)

@Serializable
data class Vote(@SerialName("member_id") val memberId: String)

@Serializable
data class Cost(
    val id: String,
    val what: String,
    @SerialName("amount_cents") val amountCents: Long,
    @SerialName("paid_by") val paidBy: String,
    @SerialName("added_by") val addedBy: String,
    @SerialName("created_at") val createdAt: String = "",
    val shares: List<Share> = emptyList(),
)

@Serializable
data class Share(@SerialName("member_id") val memberId: String, @SerialName("share_cents") val cents: Long)

@Serializable
data class Payment(
    val id: String,
    @SerialName("from_member") val from: String,
    @SerialName("to_member") val to: String,
    @SerialName("amount_cents") val amountCents: Long,
    @SerialName("recorded_by") val recordedBy: String,
    @SerialName("created_at") val createdAt: String = "",
)

@Serializable
data class Balance(@SerialName("member_id") val memberId: String, val name: String, @SerialName("net_cents") val cents: Long)

@Serializable
data class Settlement(
    @SerialName("from_member") val from: String,
    @SerialName("to_member") val to: String,
    @SerialName("amount_cents") val amountCents: Long,
)

@Serializable
data class DateOption(
    @SerialName("start_date") val startDate: String,
    @SerialName("end_date") val endDate: String,
    @SerialName("free_members") val freeMembers: List<String>,
) {
    val start: LocalDate get() = LocalDate.parse(startDate)
}

@Serializable
data class TripPreview(
    val name: String,
    val cover: String,
    val nights: Int,
    @SerialName("member_names") val memberNames: List<String> = emptyList(),
)

@Serializable
data class Profile(val id: String, @SerialName("display_name") val displayName: String)

@Serializable
data class Block(@SerialName("blocked_id") val blockedId: String)

/** What the database works out for one trip. */
data class TripSums(
    val balances: List<Balance> = emptyList(),
    val settlements: List<Settlement> = emptyList(),
    val bestDates: List<DateOption> = emptyList(),
)

// Wording and sums shared by the screens

fun plural(count: Int, word: String): String = "$count $word" + if (count == 1) "" else "s"

fun money(cents: Long, currency: String): String =
    NumberFormat.getCurrencyInstance().apply {
        this.currency = Currency.getInstance(currency)
        minimumFractionDigits = 2
        maximumFractionDigits = 2
    }.format(BigDecimal.valueOf(cents, 2))

/** "12.5" or "12,50" in cents, or null when it isn't an amount between one cent and 999,999.99. */
fun parseCents(text: String): Long? {
    val clean = text.trim().replace(',', '.')
    if (!Regex("""\d{0,6}(\.\d{0,2})?""").matches(clean)) return null
    val amount = clean.toBigDecimalOrNull() ?: return null
    return amount.setScale(2, RoundingMode.UNNECESSARY).unscaledValue().toLong().takeIf { it > 0 }
}

/** An even split. Leftover cents go to the first people, one each, exactly as the database does it. */
fun evenShares(cents: Long, count: Int): List<Long> =
    List(count) { cents / count + if (it < cents % count) 1 else 0 }

fun dateRange(start: LocalDate, nights: Int, locale: Locale = Locale.getDefault()): String {
    val end = start.plusDays(nights.toLong())
    val day = DateTimeFormatter.ofPattern("MMM d", locale)
    return if (start.month == end.month) "${start.format(day)} to ${end.dayOfMonth}" else "${start.format(day)} to ${end.format(day)}"
}

/**
 * Just enough letters of each name to tell people apart: Maya and Mia are "Ma" and "Mi", not both "M".
 * Stops at three letters, which is what fits in a circle.
 */
fun initials(names: List<String>): List<String> = names.mapIndexed { i, name ->
    val others = names.filterIndexed { j, _ -> j != i }
    val length = (1..3).firstOrNull { n -> others.none { it.take(n).equals(name.take(n), ignoreCase = true) } } ?: 3
    name.take(length).trim().replaceFirstChar { it.uppercase() }
}

fun Long.absolute(): Long = abs(this)
