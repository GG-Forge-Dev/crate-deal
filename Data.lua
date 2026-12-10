-- Los 30 Cajones arrebatados (Waylaid Crates) de WoW Forever: nivel para
-- usarlos, Favor de mercader que dan y los fardos con que se rellenan (vale
-- cualquiera de la lista).
-- Fuente de los fardos: WaylaidFavorTooltip (MIT, Copyright (c) 2026 Liam,
-- github.com/liamcooper/WaylaidFavorTooltip), contrastada con el tooltip del
-- juego. Favor: recolectados 5/10/15/20 y fabricados 10/20/30/40 según el
-- tier; el de Artesano aún no está confirmado.
local _, ns = ...

-- Favor por tier: { recolectados, fabricados }.
local FAVOR = { { 5, 10 }, { 10, 20 }, { 15, 30 }, { 20, 40 } }
local LEVEL = { 10, 10, 20, 35 }

local CRATES = {}
-- tier (1 aprendiz .. 4 artesano), fabricado, id del cajón, fardos { id, cantidad }...
local function C(tier, crafted, id, ...)
    local fills = {}
    for i = 1, select("#", ...), 2 do
        fills[#fills + 1] = { id = select(i, ...), qty = select(i + 1, ...) }
    end
    CRATES[#CRATES + 1] = {
        id = id, tier = tier, level = LEVEL[tier], favor = FAVOR[tier][crafted and 2 or 1],
        sure = tier < 4, fills = fills,
    }
end

-- Aprendiz
C(1, false, 248682, 2447, 20, 765, 20, 2449, 10, 785, 10, 2450, 10) -- hierbas
C(1, false, 248683, 2770, 20, 2771, 20) -- mena
C(1, false, 248684, 2589, 40, 2318, 20) -- textiles
C(1, false, 248685, 10940, 20, 10939, 4, 10978, 6, 11084, 2) -- curiosidades
C(1, true, 248702, 4231, 2, 2996, 20) -- tejidos
C(1, true, 248703, 2840, 20, 3576, 20, 2841, 10) -- lingotes
C(1, true, 248704, 4359, 16, 4361, 16, 4363, 4) -- piezas
-- Oficial
C(2, false, 248686, 3820, 10, 2453, 10, 3355, 10, 3369, 10, 3356, 10)
C(2, false, 248687, 2775, 10, 2772, 20)
C(2, false, 248688, 2592, 20, 4306, 40, 2319, 20)
C(2, false, 248689, 11083, 20, 11082, 4, 11138, 6, 11139, 2)
C(2, true, 248705, 2997, 6, 4305, 10, 4233, 2)
C(2, true, 248706, 2842, 10, 3575, 20)
C(2, true, 248707, 4371, 8, 4375, 7, 4382, 4, 10558, 45)
-- Experto
C(3, false, 248690, 3357, 20, 3818, 10, 3821, 10, 3358, 10) -- hierbas terrenales
C(3, false, 248691, 3819, 10, 4625, 10, 8831, 20, 8836, 10) -- hierbas floridas
C(3, false, 248692, 2776, 10, 3858, 20)
C(3, false, 248693, 4338, 40, 4234, 20)
C(3, false, 248694, 11137, 20, 11135, 4, 11177, 6, 11178, 2)
C(3, true, 248708, 4339, 8, 4236, 2)
C(3, true, 248709, 3860, 20, 3859, 15, 3577, 10)
C(3, true, 248710, 4387, 8, 10559, 5, 10560, 12, 10561, 5)
-- Artesano
C(4, false, 248695, 13464, 10, 8838, 20, 8839, 10, 8845, 10, 8846, 10)
C(4, false, 248696, 13463, 20, 13465, 20, 13466, 20, 13467, 20)
C(4, false, 248697, 7911, 10, 10620, 20, 11370, 20)
C(4, false, 248698, 14047, 40, 4304, 20, 8170, 20)
C(4, false, 248699, 11176, 20, 11175, 4, 14343, 6, 14344, 2)
C(4, true, 248711, 14048, 8, 8172, 2)
C(4, true, 248712, 11371, 2, 6037, 10, 12359, 20)
C(4, true, 248713, 15994, 5, 18631, 5, 16000, 2)

ns.CRATES = CRATES
ns.BY_CRATE = {}
ns.WANTED = {} -- cajones y fardos: lo único que la tira consulta en la subasta
for _, c in ipairs(CRATES) do
    ns.BY_CRATE[c.id] = c
    ns.WANTED[c.id] = true
    for _, f in ipairs(c.fills) do ns.WANTED[f.id] = true end
end
