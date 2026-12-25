package com.roopesh.bunchaway.data

/** A made-up trip for checking the screens without a server. Debug builds only: start the app with the extra "demo". */
object Demo {
    const val USER = "u-you"
    private val all = listOf("you", "maya", "dev", "sofia", "mia")

    private fun member(id: String, name: String, order: Int, free: List<Int>) = Member(
        id, "u-$id", name, if (order == 1) "organizer" else "member", "$order",
        freeDays = free.map { FreeDay("2027-04-%02d".format(it)) },
    )

    private fun cost(id: String, what: String, cents: Long, by: String, split: List<String>) =
        Cost(id, what, cents, by, by, id, split.zip(evenShares(cents, split.size)) { who, share -> Share(who, share) })

    val trip = Trip(
        id = "demo", name = "Spring getaway", cover = "countryside", nights = 3, inviteCode = "SPRNG7",
        everyone = listOf(
            member("you", "Ana", 1, listOf(16, 17, 18)),
            member("maya", "Maya", 2, (8..12) + (15..20) + (22..26)),
            member("dev", "Dev", 3, (9..11) + (14..19) + (23..25)),
            member("sofia", "Sofia", 4, (1..4) + (15..18) + (22..30)),
            member("mia", "Mia", 5, (10..18) + listOf(24, 25)),
        ),
        places = listOf(
            Place("1", "Acadia", "maya", "1", listOf("maya", "sofia", "mia").map(::Vote)),
            Place("2", "Outer Banks", "dev", "2", listOf("dev", "mia").map(::Vote)),
            Place("3", "Shenandoah", "you", "3", listOf("you", "maya").map(::Vote)),
        ),
        costs = listOf(
            cost("1", "Van deposit", 25000, "maya", all),
            cost("2", "Planning dinner", 14000, "you", all),
            cost("3", "Park passes", 6000, "dev", all - "maya"),
        ),
    )

    val sums = TripSums(
        balances = listOf("you" to 4700L, "maya" to 17200L, "dev" to -3300L, "sofia" to -9300L, "mia" to -9300L).map { (id, cents) -> Balance(id, id, cents) },
        settlements = listOf(
            Settlement("mia", "maya", 9300), Settlement("sofia", "maya", 7900),
            Settlement("dev", "you", 3300), Settlement("sofia", "you", 1400),
        ),
        bestDates = listOf(DateOption("2027-04-15", "2027-04-18", listOf("maya", "dev", "sofia", "mia"))),
    )
}
