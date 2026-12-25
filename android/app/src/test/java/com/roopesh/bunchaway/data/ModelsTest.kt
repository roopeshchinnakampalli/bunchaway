package com.roopesh.bunchaway.data

import java.time.LocalDate
import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ModelsTest {
    @Test
    fun `initials use just enough letters to tell people apart`() {
        assertEquals(listOf("Ma", "D", "Mi", "S"), initials(listOf("Maya", "Dev", "Mia", "Sofia")))
        assertEquals(listOf("Sam", "Sam"), initials(listOf("Sam", "Sam")))
        assertEquals(listOf("A"), initials(listOf("ana")))
    }

    @Test
    fun `amounts are read in cents`() {
        assertEquals(1250L, parseCents("12.5"))
        assertEquals(1250L, parseCents("12,50"))
        assertEquals(5L, parseCents(".05"))
        assertEquals(700L, parseCents("7."))
        listOf("", ".", "0", "0.00", "abc", "-5", "1.234", "1234567").forEach { assertNull(it, parseCents(it)) }
    }

    @Test
    fun `an uneven split loses nothing`() {
        assertEquals(listOf(3334L, 3333L, 3333L), evenShares(10000, 3))
        assertEquals(1L, evenShares(1, 4).sum())
    }

    @Test
    fun `date ranges name the second month only when it changes`() {
        assertEquals("Apr 15 to 18", dateRange(LocalDate.of(2027, 4, 15), 3, Locale.US))
        assertEquals("Apr 29 to May 2", dateRange(LocalDate.of(2027, 4, 29), 3, Locale.US))
    }
}
