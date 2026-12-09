(function (initialSpeed, enabled) {
    'use strict';
    if (location.protocol !== 'https:' || location.hostname !== 'cqmth.asia') return;
    var key = '__POKECATCH_SPEED_V1__';
    if (!window[key]) {
        window[key] = {
            speed: 1,
            enabled: false,
            setSpeed: function (value) {
                if ([1, 5, 10, 15, 20].indexOf(value) === -1) return false;
                this.speed = value;
                return true;
            }
        };
    }
    window[key].enabled = enabled === true;
    window[key].setSpeed(initialSpeed);
    return window.__POKECATCH_NATIVE_SPEED_READY__ === true;
})(__POKECATCH_INITIAL_SPEED__, __POKECATCH_ENABLED__);
