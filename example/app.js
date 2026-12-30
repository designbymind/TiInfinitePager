const InfinitePager = require('ti.infinitepager');
const window = Ti.UI.createWindow({ backgroundColor: '#121826' });

const pages = ['#17557A', '#655091', '#21684E', '#833C56', '#75532E'].map(function (color, index) {
    const page = Ti.UI.createView({ backgroundColor: color });
    page.add(Ti.UI.createLabel({
        text: 'Page ' + (index + 1),
        color: '#FFFFFF',
        font: { fontSize: 34, fontWeight: 'bold' }
    }));
    return page;
});

const pager = InfinitePager.createView({
    views: pages,
    cacheSize: pages.length,
    pagingDirection: 'horizontal',
    infinite: true,
    left: 18,
    right: 18,
    clipViews: false
});
pager.addEventListener('postlayout', function () {
    const bounds = pager.rect;
    if (bounds.width && bounds.height) {
        pager.hitRect = { x: -18, y: 0, width: bounds.width + 36, height: bounds.height };
    }
});
const pageDots = InfinitePager.createNativePagingControl({
    pager: pager,
    direction: 'vertical',
    right: 8,
    width: 44,
    height: 220,
    pagingControlBackgroundStyle: 'minimal',
    pageIndicatorColor: '#C0CBE0',
    currentPageIndicatorColor: '#FFE291',
    preferredIndicatorImage: Ti.UI.iOS.systemImage('circle.fill')
});
pageDots.setIndicatorImageForPage(Ti.UI.iOS.systemImage('star.fill'), 1);
const navigation = Ti.UI.createView({ layout: 'horizontal', width: Ti.UI.SIZE, height: Ti.UI.SIZE, bottom: 64 });
const previous = Ti.UI.createButton({ title: 'Previous' });
const next = Ti.UI.createButton({ title: 'Next' });
navigation.add(previous);
navigation.add(next);

function movePrevious() {
    pager.movePrevious(false);
}

function moveNext() {
    pager.moveNext(false);
}

function onChange(event) {
    Ti.API.info('Page ' + event.previousPage + ' → ' + event.currentPage);
}

function onClose() {
    pager.removeEventListener('change', onChange);
    previous.removeEventListener('click', movePrevious);
    next.removeEventListener('click', moveNext);
    pageDots.pager = null;
    pager.views = [];
    window.removeEventListener('close', onClose);
}

pager.addEventListener('change', onChange);
previous.addEventListener('click', movePrevious);
next.addEventListener('click', moveNext);
window.addEventListener('close', onClose);
window.add(pager);
window.add(pageDots);
window.add(navigation);
window.open();
