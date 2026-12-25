package com.roopesh.bunchaway.ui

import android.app.Activity
import androidx.annotation.DrawableRes
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowCompat
import com.roopesh.bunchaway.data.Member
import com.roopesh.bunchaway.data.Trip
import com.roopesh.bunchaway.data.initials

// Type

val Display = TextStyle(fontSize = 44.sp, lineHeight = 48.sp, fontWeight = FontWeight.Bold, letterSpacing = (-1.2).sp)
val Heading = TextStyle(fontSize = 34.sp, lineHeight = 40.sp, fontWeight = FontWeight.Bold, letterSpacing = (-0.7).sp, color = Ink)
val Title = TextStyle(fontSize = 20.sp, lineHeight = 25.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-0.3).sp, color = Ink)
val RowTitle = TextStyle(fontSize = 17.sp, lineHeight = 22.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-0.2).sp, color = Ink)
val Body = TextStyle(fontSize = 16.sp, lineHeight = 22.sp, color = Muted)
val Small = TextStyle(fontSize = 14.sp, lineHeight = 19.sp, color = Muted)

// People

/** How one person looks on one trip: their name, their letters and their color. */
data class Friend(val id: String, val name: String, val letters: String, val color: Color, val isMe: Boolean)

fun Trip.friends(userId: String?): Map<String, Friend> {
    val all = everyone.sortedWith(compareBy({ it.joinedAt }, { it.id }))
    val names = all.map { if (it.userId == userId) "You" else it.name }
    val letters = initials(names)
    var next = 0
    return all.mapIndexed { i, member ->
        val me = member.userId == userId
        val color = if (me) Sunny else FriendColors[next++ % FriendColors.size]
        member.id to Friend(member.id, names[i], letters[i], color, me)
    }.toMap()
}

fun Map<String, Friend>.of(member: Member?): Friend = of(member?.id)
fun Map<String, Friend>.of(id: String?): Friend = this[id] ?: Friend("", "Former member", "?", NotYet, false)

@Composable
fun Avatar(friend: Friend, size: Dp, modifier: Modifier = Modifier, ring: Color? = null) {
    Box(
        modifier
            .size(size)
            .then(if (ring != null) Modifier.border(2.dp, ring, CircleShape).padding(2.dp) else Modifier)
            .clip(CircleShape)
            .background(Brush.linearGradient(listOf(lerp(friend.color, Color.White, 0.35f), friend.color)))
            .clearAndSetSemantics { contentDescription = friend.name },
        contentAlignment = Alignment.Center,
    ) {
        Text(friend.letters, fontSize = (size.value * if (friend.letters.length > 2) 0.3f else 0.38f).sp, fontWeight = FontWeight.SemiBold, color = Ink, maxLines = 1)
    }
}

@Composable
fun Avatars(friends: List<Friend>, size: Dp, modifier: Modifier = Modifier, most: Int = 6) {
    Row(modifier, horizontalArrangement = Arrangement.spacedBy(-(size / 12)), verticalAlignment = Alignment.CenterVertically) {
        friends.take(most).forEach { Avatar(it, size, ring = Color.White) }
        if (friends.size > most) Avatar(Friend("", "${friends.size - most} more", "+${friends.size - most}", NotYet, false), size, ring = Color.White)
    }
}

/** One segment per person, in their color when [on] says so. */
@Composable
fun Strap(friends: List<Friend>, on: (Friend) -> Boolean, modifier: Modifier = Modifier, off: Color = NotYet, gap: Dp = 2.dp) {
    Row(modifier, horizontalArrangement = Arrangement.spacedBy(gap)) {
        friends.forEach { Box(Modifier.weight(1f).fillMaxSize().clip(RoundedCornerShape(3.dp)).background(if (on(it)) it.color else off)) }
    }
}

// Pictures

@Composable
fun CoverImage(@DrawableRes image: Int, modifier: Modifier = Modifier, alignment: Alignment = Alignment.Center) {
    Image(painterResource(image), contentDescription = null, modifier, contentScale = ContentScale.Crop, alignment = alignment)
}

/** Darkens the bottom of a picture so white words on it can be read. */
fun Modifier.scrim(from: Float = 0.35f, strength: Float = 0.76f): Modifier =
    background(Brush.verticalGradient(from to Color.Transparent, 1f to Color(0xFF061E30).copy(alpha = strength)))

/** Dark or light clock and battery icons, whichever can be read on this screen. */
@Composable
fun StatusBar(darkIcons: Boolean) {
    val view = LocalView.current
    LaunchedEffect(darkIcons) {
        val window = (view.context as? Activity)?.window ?: return@LaunchedEffect
        WindowCompat.getInsetsController(window, view).isAppearanceLightStatusBars = darkIcons
    }
}

// Controls

@Composable
fun BigButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    color: Color = Lagoon,
    textColor: Color = Color.White,
    busy: Boolean = false,
    @DrawableRes logo: Int? = null,
) {
    Button(
        onClick = onClick,
        enabled = !busy,
        modifier = modifier.fillMaxWidth().heightIn(min = 54.dp),
        shape = RoundedCornerShape(27.dp),
        colors = ButtonDefaults.buttonColors(color, textColor, color, textColor),
    ) {
        if (busy) CircularProgressIndicator(Modifier.size(22.dp), color = textColor, strokeWidth = 2.5.dp)
        else {
            if (logo != null) Image(painterResource(logo), null, Modifier.padding(end = 10.dp).size(20.dp))
            Text(text, fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
        }
    }
}

@Composable
fun SmallButton(text: String, onClick: () -> Unit, modifier: Modifier = Modifier) {
    Button(onClick, modifier.heightIn(min = 44.dp), shape = RoundedCornerShape(22.dp)) {
        Text(text, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
    }
}

/** A round button that floats over the content. */
@Composable
fun RoundButton(icon: ImageVector, label: String, onClick: () -> Unit, modifier: Modifier = Modifier, tint: Boolean = false) {
    Surface(
        onClick = onClick,
        modifier = modifier.size(48.dp),
        shape = CircleShape,
        color = if (tint) Lagoon else Color.White.copy(alpha = 0.88f),
        contentColor = if (tint) Color.White else Ink,
        shadowElevation = 4.dp,
    ) {
        Box(contentAlignment = Alignment.Center) { Icon(icon, contentDescription = label) }
    }
}

/** Floating buttons along the top of a screen. */
@Composable
fun BoxScope.TopButtons(title: String = "", content: @Composable RowScope.() -> Unit) {
    if (title.isNotEmpty()) {
        Box(Modifier.align(Alignment.TopCenter).statusBarsPadding().padding(top = 8.dp).heightIn(min = 48.dp), contentAlignment = Alignment.Center) {
            Text(title, style = RowTitle)
        }
    }
    Row(
        Modifier.align(Alignment.TopCenter).fillMaxWidth().statusBarsPadding().padding(horizontal = 16.dp, vertical = 8.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        verticalAlignment = Alignment.CenterVertically,
        content = content,
    )
}

@Composable
fun RowScope.Gap() = Spacer(Modifier.weight(1f))

@Composable
fun Panel(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    Surface(modifier.fillMaxWidth(), shape = RoundedCornerShape(28.dp), color = Color.White, shadowElevation = 1.dp, content = content)
}

@Composable
fun Confirm(title: String, text: String, action: String, onDismiss: () -> Unit, onConfirm: () -> Unit) {
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = { Text(text) },
        confirmButton = { TextButton({ onDismiss(); onConfirm() }) { Text(action, color = Danger) } },
        dismissButton = { TextButton(onDismiss) { Text("Cancel") } },
    )
}
