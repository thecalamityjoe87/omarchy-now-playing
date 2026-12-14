// MPRIS positions use seconds. Prefer restarting after the opening three
// seconds, while a second press near the beginning goes to the previous track.
function canRestart(player) {
  return !!(player && player.canSeek && player.positionSupported)
}

function canGoBack(player) {
  return !!(player && (player.canGoPrevious || canRestart(player)))
}

function previousOrRestart(player) {
  if (!player) return
  if (canRestart(player) && (player.position > 3 || !player.canGoPrevious))
    player.position = 0
  else if (player.canGoPrevious)
    player.previous()
}

// Seconds as m:ss, or h:mm:ss past an hour. Bad input reads as 0:00.
function formatTime(seconds) {
  var total = Math.floor(Number(seconds))
  if (!isFinite(total) || total < 0) total = 0
  var h = Math.floor(total / 3600)
  var m = Math.floor((total % 3600) / 60)
  var s = total % 60
  var ss = (s < 10 ? "0" : "") + s
  if (h > 0) return h + ":" + (m < 10 ? "0" : "") + m + ":" + ss
  return m + ":" + ss
}

function canSeek(player) {
  return !!(player && player.canSeek && player.positionSupported && player.lengthSupported && player.length > 0)
}

if (typeof module !== "undefined")
  module.exports = { canRestart, canGoBack, previousOrRestart, formatTime, canSeek }
