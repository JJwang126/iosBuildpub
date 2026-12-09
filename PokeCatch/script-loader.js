(function () {
    'use strict';
    if (location.protocol !== 'https:' || location.hostname !== 'cqmth.asia') return;
    var descriptor = Object.getOwnPropertyDescriptor(HTMLScriptElement.prototype, 'src');
    var setAttribute = Element.prototype.setAttribute;
    var watched = new WeakSet();

    function rewrite(element, value) {
        var url;
        try { url = new URL(value, document.baseURI); } catch (_) { return value; }
        if (url.origin !== 'https://cqmth.asia' ||
            !/^\/bundle\/app\.[A-Za-z0-9]+\.js$/.test(url.pathname) || element.integrity) return value;
        // A transport/CSP failure retries the original script without adaptation.
        if (!watched.has(element)) {
            watched.add(element);
            element.addEventListener('error', function fallback(event) {
                element.removeEventListener('error', fallback, true);
                event.stopImmediatePropagation();
                descriptor.set.call(element, url.href);
            }, true);
        }
        return 'pokecatch-script://' + url.host + url.pathname + url.search + url.hash;
    }

    Object.defineProperty(HTMLScriptElement.prototype, 'src', {
        configurable: descriptor.configurable,
        enumerable: descriptor.enumerable,
        get: descriptor.get,
        set: function (value) { descriptor.set.call(this, rewrite(this, value)); }
    });
    Element.prototype.setAttribute = function (name, value) {
        if (this instanceof HTMLScriptElement && String(name).toLowerCase() === 'src') {
            value = rewrite(this, value);
        }
        return setAttribute.call(this, name, value);
    };
})();
