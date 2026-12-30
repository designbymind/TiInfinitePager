# TiInfinitePager

A native iOS pager for Titanium. It displays one Titanium view at a time, scrolls horizontally or vertically, and can wrap from last to first and first to last. The optional native page control tracks the selected view.

Requires Titanium SDK 14.0.0.GA and iOS 26.0 or later.

## Build from source

From the repository root, run the Titanium CLI with a compatible Xcode installed:

```sh
ti build -p ios --build-only --project-dir ios --sdk 14.0.0.GA
```

Titanium writes the module ZIP to `ios/dist/`.

## Use

Install the module ZIP in your Titanium module registry and add this entry to the app's `<modules>` in `tiapp.xml`:

```xml
<module platform="iphone" version="0.12.1">ti.infinitepager</module>
```

```js
const pager = require('ti.infinitepager').createView({
    views: [firstView, secondView, thirdView],
    currentPage: 0,
    pagingDirection: 'vertical',
    infinite: true,
    showPagingControl: true
});

pager.addEventListener('change', function (event) {
    Ti.API.info(event.previousPage + ' → ' + event.currentPage);
});

window.add(pager);
```

In Alloy, use `<View id="pager" module="ti.infinitepager" />` and assign the page views in the controller.

### Position the dots independently

Add the pager and UIKit's `UIPageControl` as separate views in your window:

```xml
<View id="pager" module="ti.infinitepager" pagingDirection="horizontal" />
<View id="pageDots" module="ti.infinitepager" method="createNativePagingControl"
    direction="vertical" pagingControlBackgroundStyle="minimal" right="8" width="44" height="180" />
```

```js
$.pageDots.pager = $.pager;
```

Use ordinary Alloy layout properties to place `pageDots`. UIKit handles next/previous taps, touch-and-drag scrubbing, and dot sizing for long page lists. The pager follows each page selected during the drag. The dots track the pager when you swipe its content or change its page list.

Use `createPagingControl` for individual dot buttons that jump directly to the tapped page. Both standalone controls accept `pager` and `direction`. The default `'horizontal'` lays out dots left to right, and `'vertical'` lays them out top to bottom. Change `direction` at runtime to rotate the dot layout while keeping the selected page. Give vertical dots enough height and horizontal dots enough width. Assign `pageDots.pager = null` to disconnect either control. The built-in horizontal dots are off by default.

In Classic JavaScript, use `InfinitePager.createNativePagingControl({ pager, direction: 'vertical', right: 8, width: 44, height: 180 })` and add the control directly to the window.

### Style the page indicators

Set these on the pager for its built-in dots, or directly on a standalone control. Each control has its own style.

| API | Behavior |
| --- | --- |
| `pagingControlColor` | Background color of the paging control. |
| `pagingControlBackgroundStyle` | Standalone native control only. Use `'minimal'` for bare dots, `'automatic'` for UIKit's adaptive background, or `'prominent'` for the default capsule. |
| `pageIndicatorColor` | Tint for unselected indicators. |
| `currentPageIndicatorColor` | Tint for the selected indicator. |
| `preferredIndicatorImage` | Default image for all page indicators. Accepts a local image path or a Titanium blob, including an SF Symbol from `Ti.UI.iOS.systemImage()`. |
| `setIndicatorImageForPage(image, pageIndex)` | Overrides the image at a zero-based page index. Pass `null` as the image to restore the preferred image or default dot at that index. |

```js
pageDots.pagingControlColor = '#24314B';
pageDots.pageIndicatorColor = '#C0CBE0';
pageDots.currentPageIndicatorColor = '#FFE291';
pageDots.preferredIndicatorImage = Ti.UI.iOS.systemImage('circle.fill');
pageDots.setIndicatorImageForPage(Ti.UI.iOS.systemImage('star.fill'), 1);
```

Set any of the color or preferred image properties to `null` to restore its default.

### Pager API

| API | Behavior |
| --- | --- |
| `views` | Array of unique, unparented Titanium views. Reordering keeps the selected view when possible. When replacing the selected view, the previous index is clamped to the new range. |
| `currentPage` | Zero-based index of the settled page. Defaults to `0`. Assign a valid index to jump immediately. |
| `pagingDirection` | `'horizontal'` (default) or `'vertical'`. Vertical pages snap to the pager's height. Changing direction at runtime keeps the selected page. Set `direction` on the standalone dots to orient them separately. |
| `infinite` | Wraps in both directions when there are at least two pages. Defaults to `true`. |
| `cacheSize` | Number of pages to keep laid out in the scroll view, including the selected page. Defaults to `3`. Smaller values use `3`, and the effective cache is capped by the number of pages. Set to `views.length` to keep every page ready, including offscreen pages. |
| `disableBounce` | Set to `true` for hard edges in finite mode. Defaults to `false`, allowing native bounce at the first and last pages when `infinite` is `false`. |
| `clipViews` | Defaults to `true`. Set to `false` to allow wider pages to draw outside the pager and to reveal adjacent pages when there is room in the parent. |
| `clipMode` | Titanium's explicit `Ti.UI.iOS.CLIP_MODE_ENABLED` or `CLIP_MODE_DISABLED` overrides `clipViews`. `CLIP_MODE_DEFAULT` follows `clipViews`. |
| `hitRect` | Optional touch bounds in local points as `{ x, y, width, height }`. An area outside the pager can begin scrolling, but taps there don't reach page children. Assign `null` to restore normal hit testing. |
| `scrollingEnabled` | Defaults to `true`. Set to `false` to disable swipe paging. Child controls, page indicator navigation, and programmatic paging remain available. |
| `showPagingControl` | Shows the native dots when pages exist. Defaults to `false`. |
| `scrollToView(indexOrView, animated = true)` | Moves to a valid index or to a view in the pager. Adjacent pages animate, including the wrap. Other targets jump directly. |
| `moveNext(animated = true)` | Moves one page forward. Pass `false` to jump immediately. In infinite mode, the last page moves to the first. In finite mode, the last page stays selected. |
| `movePrevious(animated = true)` | Moves one page backward. Pass `false` to jump immediately. In infinite mode, the first page moves to the last. In finite mode, the first page stays selected. |

### Pager events

| Event | When it fires | Fields |
| --- | --- | --- |
| `scroll` | During a drag, deceleration, or animated move. `currentPage` and `view` identify the page closest to the viewport center. | `currentPage`, `currentPageAsFloat`, `view` |
| `scrollend` | When motion finishes, including a drag that settles on the same page. | `currentPage`, `view` |
| `change` | When the selected page changes. Instant jumps also fire this event. `view` is null if the selected page was removed and the pager is empty. | `currentPage`, `previousPage`, `view` |

`currentPageAsFloat` is zero-based and follows the direction of travel. Halfway from index 0 to 1 is `0.5`. With five pages, a forward wrap past index 4 passes through `4.5` before settling on index 0. A backward wrap from index 0 passes through `-0.5`. Settled indices always refer to the original page list. Instant jumps have no scroll motion.

Pages stay mounted while paging so their controls retain state. `cacheSize` controls how many of those pages are positioned and laid out ahead of scrolling. The cache can be changed at runtime. Loading remote content inside a page still follows that content's own lifecycle.

When the array is empty the pager has no selected view and reports `currentPage` as `0`.

For example, a pager with `width: '78%'`, `clipViews: false`, and a wider parent gives page content room to extend into the side margins. Keep clipping disabled on any ancestor whose bounds the content should cross. Use `hitRect` to let swipes begin in the visible margins. For example, a centered pager with `left: 18` and `right: 18` can use `{ x: -18, y: 0, width: pager.rect.width + 36, height: pager.rect.height }`. Recompute it after a layout size change. Ancestor views still need to accept touches over the extended area.

The [Classic example](example/app.js) pairs horizontal paging with vertical native dots and uses **Previous** and **Next** to jump without animation.
