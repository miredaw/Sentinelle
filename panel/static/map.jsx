// The route map. Country outlines come from Natural Earth (public domain),
// projected with mapPoint() below at 1200 × 540.
const MAP_LAND = "M1000 266l1 -1l3 2l-6 3l-9 10l4 2l3 -1l1 4l9 3l1 -5l2 1l1 -4l3 6l4 1l1 3l13 4l-7 5l-3 -1l-1 3l-3 0l-6 5l-6 -2l-10 1l-4 -4l6 -6l-5 -6l-2 3l-8 5l-5 -3l-3 4l1 7l-9 1l5 1l-2 1l1 3l-4 1l-2 5l-11 -1l-4 3l-1 5l4 1l1 3l6 1l-1 9l4 4l-7 12l-2 8l-13 -4l-4 0l0 -12l-8 -4l-6 0l-19 -14l-2 1l-5 -4l-19 -15l-2 -7l-8 -16l-4 -2l-4 1l-11 0l-6 -4l0 -7l2 -1l-4 -3l1 -4l-2 -2l-7 -1l-3 -3l-4 -1l-4 -5l-2 3l-5 0l5 7l-7 -4l-3 6l-7 1l-5 5l2 10l-1 2l-15 -1l0 -73l33 -11l4 -1l36 24l14 18l18 -3l17 2l7 -3l9 8l4 8l4 -2l-1 20l7 0l3 16l18 -1l3 3l-1 5l5 3l2 0l0 -5l9 -10l13 -8l5 -5l2 1l6 -4zM-20 34l11 2l4 3l1 4l-2 11l-5 4l1 3l-5 1l-3 1l2 1l0 3l-4 1l0 2l4 2l8 0l-1 4l-5 3l-1 3l-5 1zM787 558l1 2l-12 0l9 -9l0 6l2 1zM525 167l-10 0l-10 8l-4 -1l-11 3l-11 11l4 -4l-1 -3l-6 5l2 10l-4 -6l-3 1l-10 -5l-2 -1l-1 3l-2 1l-4 -3l-10 2l-9 -4l-1 -1l3 -2l-6 -3l11 2l3 -3l-3 1l-4 -2l-5 -12l3 6l-1 6l-5 0l1 -2l-3 3l-8 1l-2 6l-7 9l-8 3l1 9l-5 -3l-9 2l0 2l-6 -2l-2 -3l4 -1l0 -3l7 -8l0 -9l3 -1l0 3l2 -2l4 2l2 -1l2 2l4 -2l-3 -2l-1 -6l-4 -3l-1 -7l-6 -5l2 -6l-2 -4l-3 0l-2 -3l-3 -1l-1 1l-3 -3l-11 -5l-4 2l-6 0l-8 4l-2 5l-10 1l-7 4l-6 -4l-17 -1l-3 -2l-4 3l-2 -4l-9 -6l0 -4l6 -11l4 1l-2 -3l0 -10l15 -17l4 -1l1 -3l-1 -6l1 -2l-6 -10l-1 -7l6 1l5 -7l23 -1l18 4l2 4l6 0l0 2l2 -2l5 -1l6 2l2 2l5 -4l4 6l11 -3l6 5l1 -2l-1 -8l6 -8l9 -1l8 1l4 -6l6 1l5 -2l8 0l10 13l-1 2l-3 1l2 8l-1 2l8 2l4 -1l2 3l2 1l1 11l3 4l8 -1l7 4l12 -4l4 7l5 4l3 -3l9 5l4 -1l9 7l4 0l1 7l-7 5l5 4l-3 1l-2 5l3 1l0 5l1 1l-2 8l-13 1l-4 4l-4 1l-2 6l1 1l-1 4zM783 284l15 1l1 -2l-2 -10l5 -5l7 -1l3 -6l7 4l-5 -7l5 0l2 -3l4 5l4 1l3 3l7 1l2 2l-1 4l4 3l-2 1l0 7l6 4l11 0l4 -1l6 3l8 22l19 15l5 4l2 -1l19 14l6 0l9 5l-1 11l-11 -4l-3 6l-11 2l-5 15l-7 5l-13 3l-1 8l-5 3l-6 1l-4 -4l-7 -1l-4 -4l-2 -17l-11 0l-6 -7l-7 -4l-2 -5l-7 -3l-8 1l-4 -3l-9 -3l-3 -5l-11 0l-2 3l-13 0l-7 5l-3 6l-11 2l-2 -10l1 -19l-2 -5l-6 -3l-2 2l1 -7l5 2l-2 -3l1 -4l-8 -2l1 4l-3 -5l-1 -7l3 -12l3 4l6 0l4 4l7 -1l0 -3l5 -1l0 -3l-9 -9l-4 -12l-9 1l-3 2l-2 5l0 10l-5 -11l8 -7l16 -4l10 7l9 13l8 0zM138 432l0 14l-18 12l-2 4l1 11l-5 7l-5 3l-7 -32l-10 -8l-3 -8l-6 -4l-3 -10l0 -4l11 -12l2 -8l-2 -11l0 -7l1 -3l-2 -3l6 -5l-1 -2l9 -5l7 -3l3 1l0 3l0 -2l3 0l2 1l1 8l2 1l9 -7l1 4l-9 13l2 5l6 4l1 7l-6 10l-9 10l3 7l6 1l0 3l4 -2l4 5l-1 1l5 1zM953 362l2 -8l7 -12l-4 -4l1 -9l-6 -1l-1 -3l-4 -1l1 -5l4 -3l11 1l2 -5l4 -1l-1 -3l2 -1l-5 -1l9 -1l-1 -7l3 -4l5 3l10 -7l5 5l-6 7l4 3l5 0l-7 5l0 -2l-7 -3l-7 2l-1 4l-2 0l0 7l17 -1l5 3l8 -3l2 0l4 6l4 -2l2 3l5 -3l16 -2l2 16l3 2l4 -3l8 4l1 16l3 4l-1 1l-2 1l-3 -3l-6 0l-9 3l1 -3l-5 -1l-7 4l-3 4l-15 6l-3 -8l2 -14l-4 0l-1 -7l-5 -3l-4 2l-6 8l0 6l-10 1l-3 8l-6 -4l-12 7l-5 -4zM491 384l4 2l3 -6l4 -2l-1 -4l2 -6l5 3l6 0l11 -5l8 4l9 0l19 -7l12 0l11 -3l1 4l-8 8l-5 1l-2 3l-1 5l2 8l-3 16l-3 6l-4 1l-56 35l-7 -1l-8 -6l2 -4l-1 -6l3 -5l-1 -2l5 -2l-1 -2l4 -5l-1 -3l-2 -2l1 -2l-6 0l-1 -14l-2 -3l1 -6zM109 158l2 1l-2 9l5 1l4 3l3 -3l2 2l-1 7l-5 -1l1 8l-3 -3l-6 2l-1 -4l-2 0l-5 14l-3 -4l1 -2l-5 -3l-2 -4l-4 3l1 3l-4 4l-5 -1l-6 2l-5 -5l0 -6l-5 0l-3 2l0 3l-3 1l2 -10l4 -3l1 -4l7 -7l0 -4l5 1l4 -4l12 0l2 0l-2 -2l2 -2l5 3l4 0l5 3zM17 313l4 2l-4 7l-5 -1l-3 -4l-2 2l-2 -3l6 -4l6 -2l0 3zM33 312l-6 -2l0 -2l5 0l1 4zM-20 257l2 -3l9 3l1 5l4 -1l4 3l3 -2l6 2l1 -1l8 -1l1 3l-2 1l1 6l-17 12l-15 5l-5 4l2 3l-3 1zM298 124l-6 15l-6 1l-4 -5l-14 1l-2 5l-6 3l-5 -1l-2 2l-10 2l0 5l-9 1l-5 -1l-9 -5l-4 -8l3 -10l9 -1l5 -4l1 -4l7 -5l5 -1l0 3l3 0l4 -5l5 5l0 4l4 1l4 -5l9 2l2 -3l4 0l7 2l2 3l8 3zM210 179l-2 0l-2 3l-8 4l0 7l-5 3l0 5l-7 0l-4 -4l-3 4l-11 0l4 -3l-3 -4l-1 -1l0 -3l-2 0l3 -4l-4 -2l5 -5l12 3l5 -5l15 -1l2 -4l3 0l3 7zM300 226l-4 5l-1 4l3 7l6 5l0 2l-4 4l-3 1l1 7l-2 3l-12 2l2 -9l-5 -1l0 -2l-8 -8l-3 1l0 3l-4 4l-16 -12l0 -3l3 1l1 -2l-4 -6l5 -1l-7 -7l2 -5l2 -6l-6 0l2 -6l4 -1l-5 -4l0 -2l-2 -2l-1 -5l3 -3l4 0l3 -3l9 0l9 8l0 6l11 7l-2 2l2 3l-2 1l10 6l6 -3l2 1l2 1l-3 1l-1 2l3 4zM508 560l-27 -41l-7 -1l-1 1l5 -22l16 3l6 -5l4 -6l10 -2l3 -6l5 -3l-15 -17l29 -8l3 -2l17 3l18 10l45 36l40 3l3 8l11 0l6 10l0 3l6 4l-1 1l3 4l11 9l-2 -1l3 6l-1 4l-2 -1l5 10zM1220 -20l0 134l-13 -2l-4 -10l-9 -4l-6 -12l-8 -5l-9 2l-4 4l-15 -1l-1 -5l-4 0l0 -5l-5 -2l-5 2l0 6l-6 4l-31 -59l-20 -19l-1 -3l3 0l3 -7l-20 9l-3 5l-6 1l-5 5l-2 4l-2 -3l-5 -1l-7 4l-1 -6l5 -5l0 -4l-6 3l-5 -4l-4 0l-1 3l-2 1l-3 -9l-3 3l-10 1l-3 -1l1 -10l-4 -14l-39 0l0 4l-7 3l-33 6l-5 7l-3 -1l-6 0l-37 11l-10 -2l-4 10l8 3l-4 2l-1 3l7 2l5 3l1 2l-1 2l-14 -1l-4 7l3 8l-14 10l6 3l1 3l13 5l3 3l-3 11l-6 3l-8 1l-5 -4l-4 6l-4 2l-1 -3l-8 -2l-8 -8l-7 -1l-3 4l-3 1l-6 -4l-6 2l-2 -1l-6 7l-6 3l-15 -10l-1 2l1 6l-1 3l-6 -12l-12 -10l-11 0l-5 -5l-9 5l-3 0l-3 -4l-5 -2l-8 11l-11 4l-3 6l-7 6l-3 -1l3 14l-1 2l-6 1l-9 -11l-3 -1l-3 3l-1 6l-5 7l-1 7l3 5l-6 13l1 3l5 4l1 7l3 4l2 -1l10 2l12 20l-1 1l-4 -1l-2 1l1 3l10 6l-8 4l1 4l-4 -1l-5 4l-6 1l-1 3l-3 -2l1 4l-6 13l-1 -1l-5 7l1 2l4 2l4 5l2 11l3 -7l-3 17l16 24l-2 4l-5 3l-4 5l-7 -1l-8 -11l-3 1l-13 -8l1 -6l-6 -1l-6 -4l-2 3l-4 -3l-10 3l0 -3l-15 -8l-17 -1l-14 -7l-7 0l-2 3l-19 -18l-7 -3l-5 -5l-5 0l-5 -6l-8 -3l0 -1l5 -2l-4 -2l2 -1l6 3l6 -2l-1 -4l5 -9l1 -1l1 2l2 -3l4 0l-6 -6l-2 -1l-2 -4l10 -1l-1 -3l12 -5l-1 -5l-7 3l-2 0l3 -3l-3 1l-5 3l1 -4l-1 -1l1 -5l5 -2l3 -4l14 -1l2 -8l-1 -1l0 -5l-3 -1l2 -5l3 -1l-5 -4l7 -5l-1 -7l-4 0l-9 -7l-4 1l-9 -5l-3 3l-5 -4l-4 -7l-12 4l-7 -4l-8 1l-3 -4l-1 -11l-2 -1l-2 -3l-4 1l-8 -2l1 -2l-2 -8l3 -1l1 -2l-10 -13l-8 0l-5 2l-6 -1l-4 6l-5 -1l-3 -5l0 -11l-5 -6l3 -4l10 2l8 -6l0 -2l-3 -3l0 -4l-4 -2l-7 0l1 -6l-6 -4l-4 -7l1 -4l-5 -4l2 -9zM273 -20l-3 4l4 2l4 0l1 -6l19 2l4 5l-2 10l1 3l-46 -2l4 -5l2 -7l6 -1l5 -5zM458 188l1 -3l2 1l10 5l3 -1l2 4l3 2l6 8l10 -3l6 2l-2 6l-8 2l-1 -2l-5 0l-5 6l-9 1l-6 6l-6 0l-3 -2l2 -7l0 -4l-10 -6l-4 1l-2 -2l17 -11l-1 -3zM380 201l2 3l6 2l0 -2l9 -2l5 3l-2 9l-8 2l1 -5l-3 1l-1 8l1 -1l-4 6l-1 11l-5 0l-5 -5l-6 0l-5 -3l-13 3l-10 7l-33 -4l-5 0l0 -2l2 -3l-8 -7l3 -3l-3 -2l-6 3l-10 -6l2 -1l-2 -3l2 -2l-8 -5l-3 -5l0 -3l-8 -7l6 -1l2 -2l6 -1l12 -26l4 -5l5 -1l8 -6l15 3l5 0l6 4l7 -4l10 -1l2 -5l6 -1l4 2l9 18l7 7l2 8l-2 14l1 6l-1 1l2 3zM708 560l4 -9l2 -1l2 2l3 4l-1 4zM313 68l1 5l6 10l-1 2l1 6l-10 8l-11 15l3 11l-12 -4l-2 -3l-3 -2l-8 0l-3 3l-8 -2l-4 5l-5 -1l1 -4l-5 -5l-4 5l-3 0l-6 -11l-8 -4l-2 2l-3 -3l1 -5l-4 1l-8 -3l1 4l-5 3l-6 -7l2 -2l0 -3l-5 0l-9 -4l-2 -4l-4 -1l0 3l-2 1l3 -9l-2 -5l-2 -2l-2 -7l2 -6l-3 -6l1 -4l-7 -9l4 -8l-2 -12l4 2l0 -5l-5 -2l29 -9l5 -7l19 -6l7 -1l6 4l-5 -2l3 6l5 4l9 -2l37 2l10 -1l8 5l8 32l0 4l-8 5l-3 5l7 6l-2 8l1 4zM1084 389l4 10l-6 6l-8 1l-7 3l-19 -4l-5 2l-1 3l-1 2l3 2l-1 3l5 2l-4 4l2 4l-2 5l4 4l1 3l5 1l0 4l8 2l1 3l-11 7l0 11l1 2l-4 3l-6 7l0 4l-2 2l-6 3l-6 14l-9 5l-7 13l-15 4l-3 -3l-3 -2l-12 14l-2 7l10 3l-1 11l3 3l5 0l0 3l-60 0l-2 -1l-3 1l-65 0l3 -11l5 -3l3 -3l11 -1l2 -8l-2 -2l-6 0l0 -16l-3 0l-3 -3l-7 -2l-15 -22l24 7l16 -1l7 2l5 -3l10 0l16 -5l2 -16l7 -8l9 1l4 -2l-2 -3l8 -5l7 0l4 3l6 -5l-1 -9l4 -10l6 -1l5 -5l-6 -9l0 -2l11 1l6 -2l1 -5l-2 -3l10 -12l-3 -11l-4 -4l7 -7l14 -7l17 -1l3 1l9 -4l6 1l5 1l1 3l6 2l2 5l-1 6l3 4l6 -1l0 2l3 2zM787 558l-2 -1l0 -6l-1 0l2 -2l3 -2l-2 11zM58 86l-4 0l-1 -2l2 -7l-5 -3l-3 0l-3 -4l-3 1l-1 -2l-2 2l-2 -2l-2 3l-11 -2l-2 -2l4 -1l8 3l-4 -3l3 -1l-4 -4l8 -12l4 -15l4 -1l7 -7l8 -4l11 0l5 3l-2 16l-5 1l1 3l4 2l-1 4l-4 3l2 3l-4 3l-6 -1l-3 2l4 8l-1 7l-4 3l3 3l-1 3zM32 71l-4 5l-5 -2l-2 1l-1 -3l1 -1l11 0zM1220 542l-5 0l-2 -3l-7 1l-7 -5l-1 -4l-8 -3l-3 2l-6 -2l-2 2l-8 -2l-1 -3l-3 0l-6 -4l-3 1l-18 -13l-3 1l-3 -2l-2 -2l0 -3l5 -12l6 -6l2 -1l3 2l4 -5l6 -1l3 1l2 4l9 7l5 1l6 7l6 -1l3 6l7 5l7 0l-1 4l8 1l5 6l2 -3zM249 240l6 8l11 6l-4 2l0 4l-4 1l-2 -3l-5 9l0 5l-13 -12l2 -2l-1 -7l2 -1l1 -4l2 -2l3 1l-1 -5l3 0zM357 142l3 -3l6 0l4 -2l11 5l3 3l1 -1l3 1l2 3l3 0l2 4l-2 6l6 5l1 7l4 3l1 6l3 2l-4 2l-2 -2l-2 0l-4 -1l-2 2l0 -3l-3 1l0 9l-7 8l0 3l-4 1l-2 -3l1 -1l-1 -6l2 -14l-2 -8l-7 -7l-9 -18l-5 -2zM284 266l10 -2l8 7l3 5l-2 7l-2 1l0 3l-11 0l-6 6l-12 -1l-4 -12l1 -7l2 0l1 -4l4 -2l4 2l4 -3zM60 100l0 4l5 4l0 2l-2 6l-6 -1l-2 -1l1 -3l-2 -6l4 -6l2 1zM301 0l-1 -5l2 -8l-4 -5l-7 0l-5 -2l71 0l-5 0l-1 4l-5 2l-5 15l3 2l1 1l-3 1l-2 -3l-6 4l-2 -1l-2 5l-6 2l-2 -2l-9 1l-3 -7l-7 -5l-2 1zM109 483l5 -3l5 -7l-1 -11l2 -4l18 -12l0 -14l11 6l7 1l8 -2l27 9l8 16l31 9l12 9l6 2l9 -4l6 -8l0 -4l-3 -10l3 -7l13 -10l12 -2l5 0l13 5l0 5l3 2l7 1l5 3l11 0l4 6l-5 5l2 9l-4 10l4 17l0 60l-219 0l-6 -10l1 -3l5 -4l0 -4l-2 -8l3 -8l-2 -22l-2 -8l-5 -8l3 -2zM493 407l6 0l-1 2l2 2l1 3l-4 5l1 2l-4 0l-1 4l0 1l-7 5l0 2l-6 1l8 -20l5 -7zM1000 305l5 -1l6 2l6 -5l3 0l1 -3l3 1l7 -5l-13 -4l-1 -3l-4 -1l-3 -6l-1 4l-2 -1l-1 5l-9 -3l-1 -4l-3 1l-4 -2l9 -10l6 -3l-5 -3l5 -8l8 -2l7 2l18 7l-1 -4l2 -8l9 -5l17 8l4 1l2 -3l17 -1l30 5l7 6l6 1l4 4l0 3l-5 1l-1 2l-15 6l-6 4l-3 6l-8 1l-10 0l-8 12l-1 -1l-9 2l-2 -6l-4 3l-6 0l0 3l-12 5l-2 5l1 4l-2 2l-10 2l-8 0l-5 3l-2 -3l-4 2l-5 -6l-9 3l-5 -3l-17 1l0 -7l2 0l1 -4l7 -2l7 3l0 2l7 -5zM673 511l-11 0l-3 -8l-13 -1l9 -15l7 -2l5 2l2 7l-2 -1l-4 4l5 0l5 14zM266 254l4 -4l0 -3l3 -1l8 8l0 2l5 1l-3 8l-3 4l-4 -2l-4 2l-1 4l-2 0l-1 -7l-6 -6l0 -4l4 -2zM1000 266l-6 4l-2 -1l-5 5l-13 8l-9 10l0 5l-2 0l-5 -3l1 -5l-3 -3l-18 1l-3 -16l-7 0l1 -20l-4 2l-4 -8l-9 -8l-7 3l-17 -2l-18 3l-14 -18l-36 -24l-37 12l0 73l-8 0l-9 -13l-10 -7l-16 4l-8 7l2 -19l-10 -2l-5 -6l-4 0l0 -7l-7 -14l-7 -3l-1 -2l2 -4l6 0l5 3l5 -1l-3 -2l-4 -6l6 -9l14 -1l11 2l-6 -5l5 -13l1 -12l-4 -4l-6 -1l-5 4l-14 -6l-11 4l-8 6l-7 2l-2 4l-10 -6l0 -3l5 1l1 -1l-6 -12l-6 -9l-14 -1l-2 -10l-5 -4l-1 -3l6 -13l-3 -5l1 -7l6 -8l1 -6l2 -2l3 1l10 12l5 -2l1 -2l-3 -14l3 1l7 -6l3 -6l11 -4l8 -11l5 2l3 4l3 0l9 -5l5 5l11 0l12 10l6 12l1 -3l-1 -6l1 -2l15 10l6 -3l6 -7l2 1l6 -2l6 4l3 -1l3 -4l5 1l5 2l5 6l9 2l0 3l4 -2l3 -6l6 4l8 -1l6 -3l1 -3l2 -8l-3 -3l-13 -5l-1 -3l-6 -3l14 -10l-3 -8l4 -7l14 1l1 -2l-1 -2l-5 -3l-7 -2l1 -3l4 -2l-8 -3l4 -10l10 2l37 -11l6 0l3 1l5 -7l33 -6l7 -3l0 -4l39 0l4 14l-1 10l3 1l10 -1l3 -3l3 9l2 -1l1 -3l4 0l5 4l6 -3l0 4l-5 5l1 6l7 -4l5 1l2 3l2 -4l5 -5l6 -1l3 -5l20 -9l-3 7l-3 0l1 3l20 19l31 59l6 -4l0 -6l5 -2l5 2l0 5l4 0l1 5l15 1l4 -4l9 -2l8 5l6 12l9 4l4 10l13 2l0 24l-6 1l-1 4l-2 6l2 13l-2 6l-11 4l-1 -3l-10 1l-13 -6l-11 34l4 4l-1 6l-4 -2l-6 1l-2 -4l-24 8l-3 2l9 3l-2 4l0 9l6 19l-5 2l2 3l-5 3l0 11l-4 -4l-7 -2l-5 -6l-31 -4l-17 1l-2 3l-4 -1l-17 -8l-9 5l-2 8l1 4l-18 -7l-7 -1l-8 1l-5 8l1 2zM490 440l8 6l7 1l28 -18l4 18l3 0l1 2l-5 4l-29 8l15 17l-5 3l-2 5l-11 3l-4 6l-6 5l-16 -3l3 -18l4 -12l2 -25l3 -2zM73 191l1 1l6 -2l4 2l5 -5l-1 -3l5 -3l1 4l5 3l-1 2l3 4l5 -14l2 0l1 4l6 -2l2 3l0 -8l5 1l1 -6l7 2l4 -5l13 -2l0 3l4 5l19 4l-5 5l4 2l-2 4l1 0l0 4l4 4l-2 1l1 -1l-2 -3l-3 1l-4 -1l-2 3l-11 3l-1 5l5 5l-4 5l2 10l17 14l6 17l8 9l9 6l14 1l-3 7l29 17l6 5l2 5l-2 5l-4 -2l-3 -6l-6 -1l-4 -3l-4 0l-5 14l8 7l1 7l-8 4l-1 7l-7 8l-5 1l-1 -5l2 -2l2 -7l4 -2l0 -3l-7 -20l-11 -4l0 -5l-3 -4l-6 2l2 -3l-6 -1l-5 -9l-10 0l-6 -4l-14 -16l-5 -3l-2 1l0 -3l-7 -8l-3 0l1 -5l-4 -13l-3 -3l-11 -6l-8 -3l-3 2l-8 9l-7 3l2 -8l-5 0l-6 -4l-1 -3l3 -5l-1 -2l-3 -2l-2 -3l7 -3l1 -3l-6 -8l4 -4zM197 342l-7 14l3 8l-3 6l-8 -1l-6 -6l-5 -1l-9 -6l-6 -2l-5 -4l5 -7l2 3l4 -3l3 0l6 4l19 -3l6 -3l2 0l-1 1zM111 292l2 8l-2 4l1 5l-2 16l-8 -2l-1 6l-5 0l-3 -5l2 -12l-2 -1l1 -7l-4 -7l0 -5l5 1l10 -8l5 5l1 2zM491 428l1 8l-2 4l-3 2l0 4l-6 -2l-3 6l0 6l3 1l-3 2l-1 4l7 -1l1 2l-8 31l-9 -29l4 -5l8 -27l4 0l7 -6zM487 446l0 11l-2 5l-8 1l1 -4l3 -2l-1 -1l-2 -1l1 -10l2 -1l6 2zM585 363l6 -5l13 3l7 -2l2 6l7 -3l9 20l6 4l7 1l-4 3l2 8l-7 6l0 4l-2 0l-1 3l1 3l-2 5l9 9l2 4l0 4l3 1l11 8l3 0l3 5l5 6l-3 14l5 0l0 9l5 3l3 5l-13 -2l-6 1l-8 13l-5 3l-24 -2l-38 -32l-25 -14l-17 -3l2 -2l-1 -2l-3 0l-4 -18l32 -18l3 -6l3 -16l-2 -8l1 -5l2 -3l5 -1l8 -9zM995 560l0 -3l-5 0l-3 -3l1 -11l-10 -3l2 -7l12 -14l3 2l3 3l15 -4l7 -13l9 -5l6 -14l6 -3l2 -2l0 -4l6 -7l4 -3l-1 -2l0 -11l11 -7l-1 -3l-8 -2l0 -4l-5 -1l-1 -3l-4 -4l2 -5l-2 -4l4 -4l-5 -2l1 -3l-3 -3l2 -4l5 -2l21 4l5 -3l8 -1l6 -6l11 -7l4 0l-1 4l2 5l3 6l5 2l4 4l-3 4l1 10l4 5l1 4l1 8l-3 2l-2 1l-3 -5l-4 1l1 6l4 4l0 11l5 -1l6 7l9 3l1 4l7 3l5 4l-3 0l-6 7l-5 15l5 4l3 -1l18 13l2 -1l7 4l3 0l1 3l8 2l2 -2l6 2l3 -2l8 3l1 4l7 5l7 -1l2 3l5 0l0 18zM292 139l9 6l2 4l-4 3l-5 1l-4 5l-13 26l-5 1l-2 2l-16 0l-3 3l-9 2l-5 3l-8 -1l-7 -4l-12 -11l-3 -7l-3 0l6 -3l-1 -9l4 -3l-4 -2l2 -2l7 1l0 -4l2 -3l9 5l14 0l0 -5l2 -1l8 -1l3 -2l4 2l6 -4l2 -5l2 -1l12 0l5 5l5 -1zM270 339l2 6l-3 -1l-1 -2l-2 1l1 -3l2 0l0 -2l1 1zM262 320l-3 -1l-3 -5l1 -1l3 0l-1 2l3 5zM311 329l1 2l9 3l2 8l5 2l-2 3l-4 -3l-2 -5l-6 -1l-7 -7l-4 0l5 -4l3 2zM349 342l-1 1l-2 -2l2 -1l-2 -4l2 -1l2 1l-1 6zM354 322l2 6l-6 -1l0 -1l2 -1l-5 0l0 -3l3 -1l4 1zM375 384l-2 -1l0 -3l3 -4l4 -1l0 1l-2 6l-3 2zM317 391l4 -1l0 2l3 2l5 -1l11 2l4 -1l1 4l7 -3l-2 5l-19 2l-2 -3l-3 -1l-13 -2l0 -5l1 0l1 -2l2 2zM353 276l3 2l1 4l-4 3l0 5l-3 5l-15 -5l-5 3l-4 -2l-6 4l-4 0l1 6l5 2l2 3l-6 -4l-3 1l4 4l-1 3l-4 -5l-3 -1l0 4l3 2l-4 -1l-1 -4l-6 -4l0 -3l-4 2l0 8l10 17l-2 1l0 -3l-4 -1l0 3l2 2l-7 3l10 4l6 6l5 1l1 11l-1 0l-7 -6l-7 3l2 4l3 1l2 3l-5 2l-3 -4l-3 0l6 20l-7 -7l-1 1l-2 6l-6 -11l-2 3l-1 2l-2 -2l-2 -4l1 -5l-8 -9l4 -6l4 0l2 -3l2 0l14 7l0 -2l4 -1l-11 -6l-1 2l-5 -1l-8 1l-2 -3l-2 3l-6 -10l5 0l0 -3l-5 1l-7 -6l-4 -7l4 0l2 -2l-2 -4l6 -2l2 -6l3 -4l-1 -4l9 0l6 -6l7 1l4 -1l0 -3l13 -1l6 -3l7 -1l3 4l3 0l4 2l10 -1l3 -2l-1 -6l4 0zM109 158l-5 -3l-4 0l-5 -3l-2 2l2 2l-2 0l-12 0l0 -12l8 -18l-10 -4l-10 0l-3 -5l-3 -1l2 -8l-3 -2l-2 -5l3 -5l0 -3l-2 -2l0 -1l-3 -4l1 -3l-3 -3l4 -3l1 -6l-4 -9l3 -2l3 1l6 -2l-1 -4l4 -3l1 -4l-5 -3l1 -3l4 0l2 -8l0 -8l-2 -2l2 -7l12 0l2 3l0 2l2 1l1 -4l2 2l0 3l2 -12l9 0l8 8l-7 -8l-5 -1l-1 -9l-4 0l0 -3l5 -2l0 -1l-4 -10l8 3l7 -1l4 4l-2 5l4 0l1 2l2 -1l6 3l4 -1l0 2l-3 5l0 2l8 1l6 -5l5 0l6 -8l7 2l6 6l4 0l2 8l6 3l2 12l-4 8l7 9l-1 4l3 6l-2 6l2 7l2 2l2 5l-4 10l-2 -1l-1 -3l-3 -1l0 3l-11 4l-9 7l-6 0l-4 5l-3 -3l2 5l4 5l-1 3l4 7l16 15l-1 5l-3 -1l-2 5l-9 5l3 5l-1 3l2 2l0 4l-5 -4l-3 0l-4 -1l0 2l-7 0l-10 4l-2 -2l-7 -1l-1 4l-2 2l0 -2l-3 -3l-4 -1l-3 1zM170 -1l0 3l-4 -1l-1 2l-3 -3l1 -6l3 -2l3 3l-1 2l2 2zM177 10l0 2l-4 0l0 -3l-2 -3l6 4zM601 288l-10 -9l-2 0l-2 3l-8 -2l-2 2l-4 -2l3 -4l1 -5l-4 -13l-10 -8l-5 -2l-7 -5l2 -3l7 0l14 7l17 1l15 8l0 3l3 0l7 -3l4 3l2 -3l6 4l6 1l-1 6l11 6l-3 5l7 7l-3 4l-17 -8l-7 5l-20 2zM108 255l2 12l-6 16l-5 -4l1 -3l-3 -1l1 -3l-2 0l1 -2l-2 -6l2 -4l7 -4l2 1l1 -6l1 4zM81 156l-4 4l-5 -1l-1 1l2 2l-8 8l-1 4l-5 6l0 4l-1 1l0 2l3 -1l0 -3l3 -2l5 0l0 6l4 4l-4 4l6 7l-1 4l-7 3l2 3l3 2l1 2l-3 5l1 3l6 4l5 0l-2 8l-5 2l-9 9l-6 3l-11 -4l-5 -4l-5 2l-9 -5l-2 1l-10 7l-3 6l3 9l-7 1l-2 1l-6 -2l-3 2l-4 -3l0 -2l-4 0l-1 -2l-9 -3l-2 3l0 -151l9 -3l5 -5l1 -15l13 -5l3 8l5 0l2 5l5 1l1 4l4 0l4 2l-1 6l6 0l4 -4l1 8l6 2l3 4l4 0l3 2l3 -1l5 2l3 5l10 0l10 4l-8 18l-1 10l1 2zM333 560l0 -60l-4 -17l4 -10l-2 -9l4 -5l4 2l7 -2l20 4l4 3l14 3l9 4l12 -7l4 -1l3 -3l7 -2l-5 3l7 -1l1 -3l6 3l5 -1l4 3l-4 -2l-1 3l3 1l1 2l3 -2l0 -1l5 4l7 -2l1 1l11 -1l4 -3l10 31l-2 4l-5 20l-3 5l-6 -5l-8 -9l-10 -23l-3 6l4 5l1 6l3 6l9 11l0 5l5 7l1 9l10 18zM146 -20l0 9l-3 1l-3 -10zM112 -12l-7 1l-8 -3l-1 -3l-1 -2l2 -1l13 0l-2 3l3 1l1 4zM127 -20l-2 3l-3 0l-6 -3zM136 -13l5 2l1 3l-3 0l-2 1l-6 -3l0 -5l5 2zM190 -17l-6 -2l0 -1l6 0l0 3zM244 114l-3 1l-7 5l-1 4l-5 4l-9 1l-2 5l-1 -2l-5 -2l-7 1l-4 -2l-12 -3l-1 5l-2 0l-1 3l-9 0l-19 -17l-5 -8l1 -3l-4 -5l-2 -5l3 3l4 -5l6 -1l9 -6l11 -4l-1 -3l4 1l2 4l4 -2l0 -3l4 1l2 4l9 4l5 0l0 3l-2 2l6 7l5 -3l-1 -4l8 3l4 -1l-1 5l3 3l2 -2l8 4l4 8zM464 399l-8 2l0 -3l-4 -1l-4 2l-3 -2l3 0l1 -3l9 0l14 -5l-9 6l1 4zM445 397l3 2l7 -1l1 3l6 -2l2 1l-1 1l-3 0l-11 7l-7 -3l-2 -4l-1 -2l6 -2zM168 200l4 2l2 -2l5 1l3 -4l4 4l7 0l0 -5l5 -3l0 -7l8 -4l1 -3l2 0l20 15l8 1l8 -4l-1 2l1 5l2 2l0 2l5 5l-4 0l-1 5l-3 1l-2 -4l-10 -1l-3 1l-2 -2l-8 0l-3 -2l-2 2l-3 -1l-4 4l-5 -4l-2 1l-1 8l6 5l2 8l14 14l1 3l5 6l-1 1l-10 -9l-7 -3l-6 1l-1 -3l-11 -10l-1 -2l5 -1l-7 -6l-2 -10l-4 -4l-3 -1l-5 10l-2 0l-3 -6l-1 -8zM238 260l1 2l-10 -7l-11 -4l3 -1l7 4l-1 -1l2 0l9 7zM1220 518l-2 3l-5 -6l-8 -1l1 -4l-7 0l-7 -5l-3 -6l-6 1l-6 -7l-5 -1l-9 -7l-2 -4l-9 0l-5 5l-6 -6l-7 -3l-1 -4l-9 -3l-6 -7l-5 2l0 -12l-5 -9l4 -2l3 5l5 -3l-2 -11l-4 -6l-1 -9l3 -5l-10 -6l-4 -11l1 -4l-14 -1l-7 -3l-1 -3l-5 1l-4 -4l1 -6l-2 -5l-6 -2l-1 -3l-12 -2l-3 -2l6 -3l2 1l3 -2l-3 -4l1 -3l-3 -7l1 -6l-8 -4l-4 3l-4 -4l0 -2l1 -3l-3 -4l1 -5l4 -2l-1 -4l2 -5l12 -5l0 -3l6 0l4 -3l2 6l9 -2l1 1l8 -12l10 0l8 -1l3 -6l6 -4l15 -6l1 -2l5 -1l-1 -12l2 -3l4 -2l-2 -3l5 -2l-6 -19l0 -9l2 -4l-9 -3l3 -2l24 -8l2 4l6 -1l4 2l1 -6l-4 -4l10 -33l14 5l10 -1l1 3l11 -4l2 -6l-2 -13l2 -6l1 -4l6 -1zM377 271l-7 1l-4 -3l-9 2l-4 5l-3 0l0 7l-3 1l-10 1l-4 -2l-3 0l-4 -4l-23 5l2 -8l-3 -5l-7 -7l3 -2l-1 -2l0 -6l3 -1l4 -6l-6 -5l-3 -7l1 -4l4 -5l5 3l-2 3l0 2l5 0l33 4l10 -7l13 -3l5 3l6 0l5 5l5 0l-1 7l-5 0l-3 4l-1 9l-5 5l3 3l4 7zM249 240l-3 0l1 5l-3 -1l-2 2l-1 4l-2 1l1 7l-1 2l-13 -8l1 -1l-5 -6l-1 -3l-14 -14l-2 -8l-6 -5l1 -8l2 -1l3 3l2 1l4 -4l3 1l2 -2l3 2l8 0l2 2l3 -1l10 1l2 4l8 0l-4 11l7 7l-5 1l4 6l-1 2l-4 0zM32 71l2 1l2 -3l2 2l2 -2l1 2l3 -1l3 4l3 0l5 3l-2 7l1 2l4 0l5 7l0 3l-3 4l-2 -1l-4 6l2 6l-1 2l-4 1l-3 -4l-6 -2l-1 -8l-4 4l-5 0l0 -6l-2 -2l-6 0l-1 -4l-5 -1l-2 -5l-4 1l-3 -4l-1 -5l10 -6l2 0l1 3l2 -1l5 2l4 -5zM432 55l-10 0l-5 5l-3 7l1 5l-1 2l-6 -5l-11 3l-4 -6l-5 4l-2 -2l-6 -2l-5 1l-2 2l0 -2l-6 0l-2 -4l-20 -4l-21 1l-5 7l-4 -1l-2 2l-1 -4l2 -8l-7 -6l3 -5l8 -5l-5 -29l9 -1l2 2l6 -2l2 -5l2 1l6 -4l1 3l3 0l0 -2l-3 -2l4 -13l6 -4l1 -4l68 0l-2 9l5 4l-1 4l4 7l6 4l-1 6l7 0l4 2l0 4l3 3l0 2l-8 6l-10 -2l-3 4l5 6l0 11l3 5zM621 316l-1 -1l4 -1l2 3l4 2l4 -2l1 4l3 2l2 7l-8 -2l-6 -5l-5 -7zM680 338l-4 1l-9 -8l4 -3l-2 -5l3 -3l-5 -5l-8 4l-14 11l-1 -6l3 0l-4 -4l2 -3l-4 0l-9 -8l4 0l1 -4l-5 -4l-3 -4l3 -4l-7 -4l1 -2l-2 -3l3 -2l19 6l2 -4l-7 -7l3 -4l5 1l8 11l7 1l4 -5l5 -3l2 -4l2 1l11 19l5 4l6 1l2 5l-6 -1l-5 2l-4 11l1 5l-3 6l-2 -2l-3 6l1 7zM109 163l2 -4l-2 -1l3 -1l7 4l0 2l2 -2l1 -4l7 1l2 2l10 -4l7 0l0 -2l4 1l3 0l5 4l0 -4l-2 -2l1 -3l-3 -4l1 -2l8 -4l2 -5l3 1l1 -5l4 3l9 0l1 -3l2 0l1 -5l12 3l4 2l7 -1l5 2l1 3l-1 4l4 8l-2 7l-4 0l-2 -1l-3 1l4 3l-4 3l1 9l-6 3l-2 4l-15 1l-5 5l-30 -6l-5 -6l0 -3l-13 2l-4 5l-7 -2l-2 -3l-3 3l-8 -4l-1 -5zM620 315l-7 -7l-5 1l-4 -2l-1 -7l2 -5l-4 -7l20 -2l3 -2l2 3l-1 2l7 4l-3 3l1 3l7 6l-1 4l-4 0l9 8l4 0l-2 3l4 4l-3 0l1 6l-5 0l-2 -7l-3 -2l-1 -4l-4 2l-4 -2l-2 -3l-4 1zM95 366l1 2l-6 5l2 3l-1 10l2 11l-2 8l-11 12l0 4l3 10l6 4l3 8l10 8l7 32l-3 2l5 9l3 10l1 19l-3 8l2 11l-5 5l-1 3l6 10l-134 0l0 -183l9 -4l20 -1l5 -3l8 -1l4 -1l14 0l8 4l17 -8l6 3l5 -1l-1 -2l11 4l9 -1zM251 273l0 -6l6 -9l1 3l4 -1l6 6l1 6l-1 13l3 6l4 1l1 5l-1 3l-2 1l-2 6l-6 2l2 4l-2 2l-4 0l-2 -7l-5 -3l-3 -4l2 0l-2 -5l4 -21l-4 -2zM936 358l17 3l5 5l12 -7l6 4l3 -8l10 -1l0 -6l6 -8l4 -2l5 3l1 7l4 0l-2 14l3 8l15 -6l3 -4l7 -4l5 1l-1 3l10 -3l5 0l3 3l-2 -1l-6 3l3 2l-7 4l-4 -1l-17 1l-16 8l-5 6l4 4l3 11l-10 12l2 3l-1 5l-6 2l-11 -1l6 13l-10 3l-3 6l-2 5l1 9l-5 4l-3 1l-2 -3l-7 0l-8 5l2 3l-6 2l-6 -1l-7 6l-3 14l2 2l-2 2l-16 5l-10 0l-5 3l-7 -2l-16 1l-24 -7l14 -18l-2 -8l-12 -2l0 -13l-4 -14l5 -7l-6 -3l0 -8l2 -3l4 0l-2 -4l5 -6l0 -7l2 -6l5 3l6 0l4 4l6 -1l5 -3l1 -8l13 -3l7 -5l5 -15l11 -2l3 -6l11 4zM1088 399l-4 -10l10 3l5 0l-11 7z";
const MAP_LIT  = "M573 280l4 2l2 -2l8 2l2 -3l2 0l13 12l1 4l-2 5l1 7l11 2l6 7l-3 -3l-3 7l-6 1l4 10l0 8l3 1l-4 8l6 4l-1 5l4 2l-1 3l-2 -1l-5 4l-2 -6l-7 2l-13 -3l-4 4l-2 1l-2 -4l-10 4l-12 0l-19 7l-9 0l-8 -4l-11 5l-6 0l-5 -3l-2 6l1 4l-4 2l-3 6l-4 -2l1 -1l-2 -6l6 -6l-2 -5l-10 6l-10 -4l-14 11l-13 3l-7 -3l-5 -6l-9 -5l-6 -1l-6 1l-2 10l-3 -1l-8 3l-6 -3l-4 -7l-2 1l-8 -3l-4 3l1 -2l-9 1l8 -2l4 -4l-15 1l1 -3l3 0l-4 -4l-3 -5l3 -2l0 -4l-14 -6l2 -1l0 -5l4 5l1 -1l6 -1l-4 0l-2 -5l4 -3l-3 -1l0 -3l-2 -4l3 -4l-12 0l2 -9l8 -8l8 -1l2 3l4 0l2 -1l-2 -2l2 -1l2 1l-1 2l16 0l-4 -3l3 -2l13 -2l-11 -4l-1 -1l2 -4l30 2l3 -4l12 -8l16 -6l20 1l4 -2l2 1l-1 3l3 3l4 2l7 -1l2 5l3 3l5 -2l4 3l20 5l15 -3l12 3l18 -11zM377 271l3 8l12 7l-1 4l-12 -2l-9 3l-4 5l-7 4l-8 8l1 -5l8 -6l-10 0l-1 -2l4 -4l0 -6l4 -3l-1 -4l-3 -2l3 -4l10 -3l4 3l7 -1zM786 537l-4 4l-7 2l-2 -1l7 -3l0 -2l6 -1l1 1l-1 0zM753 358l11 -2l3 -6l7 -5l13 0l2 -3l11 0l3 5l9 3l4 3l8 -1l7 3l2 5l7 4l6 7l11 0l3 20l-3 5l0 7l-5 6l2 4l-4 0l-2 3l0 8l6 3l-5 7l4 14l0 13l12 2l2 8l-14 18l15 22l7 2l3 3l3 0l0 16l6 0l2 2l-2 7l-11 2l-3 3l-5 3l-3 11l-40 0l-23 -4l-4 -17l-4 -5l-9 0l-20 10l-7 -3l-8 -1l-15 -9l-3 -5l-7 -3l-6 -1l-4 -4l-4 -10l-3 -4l1 -2l-3 -1l-1 -5l-7 -8l-1 -5l-7 3l-8 -5l3 -2l-3 -1l-2 7l-5 2l-2 -1l-1 -4l-5 -3l0 -9l-5 0l3 -14l-7 -11l-4 0l-11 -8l-3 -1l0 -4l-2 -4l-9 -9l2 -5l-1 -3l1 -3l2 0l0 -4l7 -6l-2 -8l4 -3l-7 -1l-6 -4l-2 -6l-3 -2l-3 -15l-4 -2l1 -5l-6 -4l4 -8l-3 -1l0 -8l-4 -10l6 -1l3 -7l12 15l10 2l6 0l13 -11l8 -4l5 5l-3 3l2 5l-4 3l9 8l4 -1l3 14l4 3l11 2l6 7l8 5l16 3l23 -6l2 0l-4 1l5 1l-1 -10z";

// Where a country's pin goes: [label, longitude, latitude]
const PLACES = {
  TR:['Istanbul',29,41], IR:['Tehran',51.4,35.7], DE:['Frankfurt',8.7,50.1], AT:['Vienna',16.4,48.2],
  NL:['Amsterdam',4.9,52.4], FR:['Paris',2.4,48.9], GB:['London',2,51.5], CH:['Zurich',8.5,47.4],
  IT:['Milan',9.2,45.5], PL:['Warsaw',21,52.2], CZ:['Prague',14.4,50.1], HU:['Budapest',19,47.5],
  RO:['Bucharest',26.1,44.4], BG:['Sofia',23.3,42.7], GR:['Athens',23.7,38], UA:['Kyiv',30.5,50.5],
  SE:['Stockholm',18.1,59.3], FI:['Helsinki',24.9,60.2], RU:['Moscow',37.6,55.8], LT:['Vilnius',25.3,54.7],
  AZ:['Baku',49.9,40.4], AM:['Yerevan',44.5,40.2], GE:['Tbilisi',44.8,41.7], IQ:['Baghdad',44.4,33.3],
  IL:['Tel Aviv',34.8,32.1], CY:['Nicosia',33.4,35.2], AE:['Dubai',55.3,25.2],
};
// "You" is only known by country, so inside a country that already has a pin it
// gets a second city instead of sitting on top of the first one.
const PLACES_YOU = { TR:[32.9,39.9], IR:[51.7,32.4], DE:[13.4,52.5] };

// The browser's time zone places "You" when the server cannot tell the country.
const ZONES = { Istanbul:'TR', Tehran:'IR', Berlin:'DE', Vienna:'AT', Amsterdam:'NL', Paris:'FR', London:'GB', Zurich:'CH',
  Rome:'IT', Warsaw:'PL', Prague:'CZ', Budapest:'HU', Bucharest:'RO', Sofia:'BG', Athens:'GR', Kyiv:'UA', Kiev:'UA', Stockholm:'SE',
  Helsinki:'FI', Moscow:'RU', Vilnius:'LT', Baku:'AZ', Yerevan:'AM', Tbilisi:'GE', Baghdad:'IQ', Jerusalem:'IL', Nicosia:'CY', Dubai:'AE' };
const zoneCountry = () => ZONES[Intl.DateTimeFormat().resolvedOptions().timeZone.split('/').pop()];

// A CDN in front of an inbound: visitors enter wherever is nearest to them, so
// there is no one place to draw and nothing to ping.
const cdnName = (entry) => !entry ? null : entry.kind === 'cloudflare' ? 'Cloudflare' : entry.kind === 'relay' && !entry.cc ? 'CDN' : null;

const countryName = (cc) => {
  if (!cc) return 'Unknown';
  try { return new Intl.DisplayNames(['en'], { type:'region' }).of(cc) || cc; } catch (e) { return cc; }
};

const mapPoint = (lon, lat) => {
  const m = (a) => Math.log(Math.tan(Math.PI / 4 + a * Math.PI / 360));
  const x = (lon - 2) * 14.5, y = 290 - (m(lat) - m(41)) * 14.5 * 180 / Math.PI;
  return [Math.min(770, Math.max(60, x)), Math.min(500, Math.max(48, y))];
};

// Turns one inbound from /api/routes into the stops and legs drawn on the map.
// A leg without a measured ping has ms = null and is drawn without a number.
const routePath = (r, hubCc, meCc, myPing) => {
  const pin = (cc) => { const p = PLACES[cc]; return p ? { name:p[0], at:mapPoint(p[1], p[2]) } : { name:countryName(cc), at:[60, 160] }; };
  const you = () => {
    meCc = PLACES[meCc] ? meCc : zoneCountry();
    const p = PLACES_YOU[meCc] || (PLACES[meCc] && PLACES[meCc].slice(1)) || [8.7, 50.1];
    return { name:'You', at:mapPoint(p[0], p[1]) };
  };
  const relay = r.entry && r.entry.kind === 'relay';
  const stops = [relay ? pin(r.entry.cc) : you(), pin(hubCc)];
  const legs  = [{ ms: relay ? r.entry_ms : myPing }];
  if (r.exit) { stops.push(pin(r.exit.cc)); legs.push({ ms: r.exit_ms }); }
  // Without our own ping the number covers the servers' part, and the text says so.
  const inner = !relay && myPing == null && legs.length > 1 ? legs.slice(1) : null;
  const sum   = inner || legs;
  const known = sum.every(l => l.ms != null);
  return {
    stops, legs,
    total: known ? Math.max(1, Math.round(sum.reduce((s, l) => s + l.ms, 0))) : null,
    text: inner ? `${countryName(hubCc)} to ${countryName(r.exit.cc)}`
        : relay ? `${countryName(r.entry.cc)} to ${countryName(r.exit ? r.exit.cc : hubCc)}`
                : `Comes out in ${countryName(r.exit ? r.exit.cc : hubCc)}`,
  };
};

const RouteMap = ({ path, compact }) => {
  const arcs = path.legs.map((leg, i) => {
    const [x1, y1] = path.stops[i].at, [x2, y2] = path.stops[i + 1].at;
    const dx = x2 - x1, dy = y2 - y1;
    // Bow away from the straight line; both directions bend to the same side.
    const k = (dx >= 0 ? 1 : -1) * (y2 > y1 + 60 && x1 < 350 ? -0.24 : 0.28);
    const cx = (x1 + x2) / 2 + dy * k, cy = (y1 + y2) / 2 - dx * k;
    return { d:`M${x1} ${y1}Q${cx} ${cy} ${x2} ${y2}`, ms:leg.ms, far:Math.hypot(dx, dy) > 170,
             at:[(x1 + 2 * cx + x2) / 4, (y1 + 2 * cy + y2) / 4] };
  });
  // Wide screens crop the map; keep the top, where most cities are, unless one is far south.
  const low = path.stops.some(st => st.at[1] > 410);
  return (
    <svg role="img" aria-label={`Route through ${path.stops.map(s => s.name).join(', ')}`}
      viewBox={compact ? '20 60 800 440' : '0 0 1200 540'} preserveAspectRatio={compact ? 'xMidYMid slice' : `xMinY${low ? 'Mid' : 'Min'} slice`}>
      <path d={MAP_LAND} fill="#4650f7" stroke="#2f39e6" strokeWidth="1.5"/>
      <path d={MAP_LIT} fill="#6d76ff" stroke="#2f39e6" strokeWidth="1.5"/>
      {arcs.map((a, i) => (
        <g key={a.d} fill="none">
          <path d={a.d} stroke="#fff" strokeOpacity=".3" strokeWidth="2"/>
          <path className="route-line" d={a.d} stroke="#ffc53d" strokeWidth="5" strokeLinecap="round" strokeDasharray="30 14"/>
        </g>
      ))}
      {path.stops.map((s, i) => {
        const left = i === 1 || s.at[0] > 700;
        return (
          <g key={i + s.name}>
            <circle cx={s.at[0]} cy={s.at[1]} r="16" fill="none" stroke="#fff" strokeWidth="2" opacity=".4"/>
            <circle cx={s.at[0]} cy={s.at[1]} r="8" fill="#fff"/>
            <text x={s.at[0] + (left ? -16 : i === 0 ? 26 : 18)} y={s.at[1] + (i === 0 ? 6 : 32)} textAnchor={left ? 'end' : 'start'}
              fontSize={compact ? 28 : 19} fontWeight="700" fill="#fff">{s.name}</text>
          </g>
        );
      })}
      {!compact && arcs.map((a, i) => a.ms != null && a.far && (
        <g key={i}>
          <rect x={a.at[0] - 42} y={a.at[1] - 18} width="84" height="36" rx="18" fill="#ffc53d"/>
          <text x={a.at[0]} y={a.at[1] + 6} textAnchor="middle" fontSize="18" fontWeight="700" fill="#241900">{Math.max(1, Math.round(a.ms))} ms</text>
        </g>
      ))}
    </svg>
  );
};

// Round trip from this browser to the panel. The first request opens the
// connection, so only the ones after it count. Behind a CDN the trip says more
// about the CDN than about the server, so there it returns null.
const measureMyPing = async () => {
  let best = null;
  for (let i = 0; i < 4; i++) {
    const t = performance.now();
    const res = await fetch('/api/client/ping', { cache:'no-store' });
    await res.text();
    if (/arvan|cloudflare/i.test(res.headers.get('server') || '')) return null;
    const ms = performance.now() - t;
    if (i > 0 && (best == null || ms < best)) best = ms;
  }
  return best;
};

const useWide = (query) => {
  const [ok, setOk] = React.useState(() => window.matchMedia(query).matches);
  React.useEffect(() => {
    const m = window.matchMedia(query), f = () => setOk(m.matches);
    m.addEventListener('change', f);
    return () => m.removeEventListener('change', f);
  }, [query]);
  return ok;
};

Object.assign(window, { cdnName, RouteMap, routePath, measureMyPing, countryName, PLACES, useWide });
