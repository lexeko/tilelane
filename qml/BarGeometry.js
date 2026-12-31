.pragma library

var baseHeight = 44
var statusSlotWidth = 24
var statusHorizontalPadding = 8

function sanePositive(value, fallback) {
  var number = Number(value)
  return isFinite(number) && number > 0 ? number : fallback
}

function barScale(spacingScale, scaleWithFont, fontScale) {
  var spacing = sanePositive(spacingScale, 1)
  var font = sanePositive(fontScale, 1)
  return spacing * (scaleWithFont === false ? 1 : font)
}

function barHeight(scale) {
  return baseHeight * sanePositive(scale, 1)
}

// Omarchy's bar tokens already include its font scale. Apply Tilelane's
// combined UI scale once, preserving the theme's chosen icon size.
function statusIconSize(nativeSize, scale, fontScale, scaleWithFont) {
  var nativeScale = scaleWithFont === false ? 1 : sanePositive(fontScale, 1)
  return sanePositive(nativeSize, 12) * sanePositive(scale, 1) / nativeScale
}

function statusCompact(screenWidth, scale) {
  var width = Number(screenWidth)
  var safeScale = sanePositive(scale, 1)
  if (!isFinite(width) || width <= 0) return false
  return width / safeScale < 900
}

function motionDuration(duration, reducedMotion) {
  var value = Math.max(0, Number(duration) || 0)
  return reducedMotion === true ? 0 : value
}

function taskOverflowing(contentWidth, availableWidth) {
  var content = Math.max(0, Number(contentWidth) || 0)
  var available = Math.max(0, Number(availableWidth) || 0)
  return content > available + 0.5
}

// Lower a shared cap until the tasks fit. Short titles keep their natural
// width; long titles stop shrinking at the readability floor.
function taskWidthCap(preferredWidths, availableWidth, spacing, minimumWidth) {
  var widths = preferredWidths.slice().sort(function(a, b) { return a - b })
  if (!widths.length) return 0
  var remaining = Math.max(0, availableWidth - Math.max(0, widths.length - 1) * spacing)
  for (var i = 0; i < widths.length; i++) {
    var cap = remaining / (widths.length - i)
    if (widths[i] > cap) return Math.max(minimumWidth, cap)
    remaining -= widths[i]
  }
  return widths[widths.length - 1]
}

function taskMaximumScroll(contentWidth, viewportWidth) {
  var content = Math.max(0, Number(contentWidth) || 0)
  var viewport = Math.max(0, Number(viewportWidth) || 0)
  return Math.max(0, content - viewport)
}

function taskScrollOffset(currentOffset, amount, contentWidth, viewportWidth) {
  var current = Number(currentOffset) || 0
  var delta = Number(amount) || 0
  return Math.max(0, Math.min(taskMaximumScroll(contentWidth, viewportWidth), current + delta))
}

// Keep the new task out of the edge fades. At either end the corresponding
// fade disappears; clamping permits the button to sit against that edge.
function taskRevealOffset(currentOffset, taskX, taskWidth, contentWidth, viewportWidth, fadeWidth) {
  var maximum = taskMaximumScroll(contentWidth, viewportWidth)
  var offset = taskScrollOffset(currentOffset, 0, contentWidth, viewportWidth)
  if (viewportWidth <= 0) return offset
  var fade = Math.max(0, fadeWidth)
  if (taskWidth >= viewportWidth) return taskScrollOffset(taskX, 0, contentWidth, viewportWidth)
  if (taskX < offset + (offset > 0.5 ? fade : 0))
    return taskScrollOffset(taskX - fade, 0, contentWidth, viewportWidth)
  if (taskX + taskWidth > offset + viewportWidth - (offset < maximum - 0.5 ? fade : 0))
    return taskScrollOffset(taskX + taskWidth - viewportWidth + fade, 0, contentWidth, viewportWidth)
  return offset
}

function pinDropInside(pointX, pointY, rowWidth, rowHeight, bottomPadding, pad) {
  var x = Number(pointX)
  var y = Number(pointY)
  var width = Number(rowWidth)
  var height = Number(rowHeight)
  var bottom = Math.max(0, Number(bottomPadding) || 0)
  var margin = Math.max(0, Number(pad) || 0)
  if (!isFinite(x) || !isFinite(y) || !isFinite(width) || !isFinite(height) || width <= 0 || height <= 0)
    return false
  return x >= -margin && x <= width + margin && y >= -margin && y <= height + bottom + margin
}

function pinDropIndex(dragCenterX, itemWidth, spacing, count) {
  var total = Math.floor(Number(count) || 0)
  var width = Number(itemWidth)
  var gap = Math.max(0, Number(spacing) || 0)
  var center = Number(dragCenterX)
  if (total < 2 || !isFinite(width) || width <= 0 || !isFinite(center))
    return -1
  var stride = width + gap
  if (stride <= 0)
    return -1
  return Math.max(0, Math.min(total - 1, Math.floor((center + gap / 2) / stride)))
}

function pinShiftOffset(itemIndex, sourceIndex, targetIndex, stride) {
  var item = Math.floor(Number(itemIndex))
  var source = Math.floor(Number(sourceIndex))
  var target = Math.floor(Number(targetIndex))
  var step = Number(stride)
  if (!isFinite(item) || !isFinite(source) || !isFinite(target) || !isFinite(step) || step <= 0)
    return 0
  if (source < 0 || target < 0 || source === target || item === source)
    return 0
  if (source < target && item > source && item <= target)
    return -step
  if (source > target && item >= target && item < source)
    return step
  return 0
}

function pinDraggedOffset(pointerX, pressX, itemX, itemWidth, rowWidth) {
  var pointer = Number(pointerX)
  var press = Number(pressX)
  var origin = Number(itemX)
  var width = Number(itemWidth)
  var totalWidth = Number(rowWidth)
  if (!isFinite(pointer) || !isFinite(press) || !isFinite(origin) || !isFinite(width) || !isFinite(totalWidth))
    return 0
  var maxLeft = Math.max(0, totalWidth - width)
  var clampedLeft = Math.max(0, Math.min(maxLeft, pointer - press))
  return clampedLeft - origin
}
