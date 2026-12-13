-- Color roles are shared by the entire UI, including plain mode. The small
-- header emblems are built from horizontal runs of two-pixel squares.
local themes = {list={}, by_id={}, default='original'}

local function rgb(hex)
    return {tonumber(hex:sub(1,2),16),tonumber(hex:sub(3,4),16),tonumber(hex:sub(5,6),16)}
end

local roles = {'base','top','line','field','row','hover','button','selected',
    'primary','bright','ink','white','muted','dim','gold','red'}
local pixels = {a='primary',b='bright',g='gold',w='white',s='line',
    c=rgb('1749BC'),i=rgb('63DEFF'),t=rgb('06969F'),n=rgb('080E36')}
local function add(id, name, description, hex, emblem)
    local palette, runs = {}, {}
    local n = 0
    for code in hex:gmatch('%x%x%x%x%x%x') do
        n = n+1
        palette[roles[n]] = rgb(code)
    end
    assert(n == #roles, 'Incomplete palette for '..name)
    local width = #emblem[1]
    for y,row in ipairs(emblem) do
        assert(#row == width, 'Uneven emblem for '..name)
        local x = 1
        while x<=#row do
            local c = row:sub(x,x)
            local right = x+1
            while row:sub(right,right)==c do right=right+1 end
            if pixels[c] then
                -- Store offsets from the header icon's center in UI pixels.
                runs[#runs+1] = {x=(x-1)*2-width,y=(y-1)*2-#emblem,w=(right-x)*2,color=pixels[c]}
            end
            x = right
        end
    end
    local theme = {id=id,name=name,description=description,colors=palette,runs=runs}
    themes.list[#themes.list+1] = theme
    themes.by_id[id] = theme
end

-- Each palette follows the order in roles above. Each group is one row of four colors.
add('original', 'Original', 'Midnight & sea glass', [[
    0F1726 162235 324356 0A111E
    1A283B 2F4359 25364C 18464E
    51DEBF 86F2D3 08272C EEF4FB
    A1B6CD 7B93AB F5C776 FF9691
]], {
    '...g...........g...',
    '..gwg.........gwg..',
    '...g..ggggggg..g...',
    '.....gnnnnnnng.....',
    '...ggggnnwnngggg...',
    '.ggccgnnwbanngccgg.',
    'gccccgnwbaatngccccg',
    'gccicgnwbaatngciccg',
    '.gicigibwaattgicig.',
    '.gcicgnibaatngcicg.',
    '..gccgnibattngccg..',
    '..gccgnnbatnngccg..',
    '...gcgnnbatnngcg...',
    '...gcggnnannggcg...',
    '....ggnnnnnnngg....',
    '....g.ggggggg.g....',
})

add('crystalblue', 'Crystal Blue', 'Cobalt & ice', [[
    091449 162E85 627ED3 060E36
    112462 2446A1 203887 1C4284
    8BEBFF D4FAFF 061548 F8FBFF
    C4D6FF 96ABDA FFE39C FFBCBC
]], {
    '.....w.....','....wba....','...wwbaa...','..wwbbaas..',
    '.wwbbbbaas.','.bbwaaabbs.','..bwaaaas..','..abwaaas..',
    '...abwaa...','....aba....','.....a.....',
})

add('sandoria', "San d'Oria", 'Crimson & royal gold', [[
    250F1A 531727 955446 180A12
    401523 763141 622435 6A2934
    F5C16A FFE5A8 391005 FFF6E9
    E3BFC2 B98E99 FFDA90 FFADAE
]], {
    '.....g.....','a...gbg...a','aa..gbg..aa','abbaabaabba',
    '.abbbbbbba.','.aggggggga.','.aaaaaaaaa.','..ggggggg..',
    '..g..b..g..','...ggggg...','.....g.....',
})

add('bastok', 'Bastok', 'Gunmetal & copper', [[
    141A21 273341 62707D 0D1217
    212D39 3B4957 303E4B 533B2E
    FFA967 FFD7AB 301601 F3F7FA
    B7CEDE 8BA3B6 9CE6FA FFB1A6
]], {
    '....aaa....','.aa.aaa.aa.','.aaabbbaaa.','..ab...ba..',
    'aaab.g.baaa','aaabgggbaaa','aaab.g.baaa','..ab...ba..',
    '.aaabbbaaa.','.aa.aaa.aa.','....aaa....',
})

add('windurst', 'Windurst', 'Canopy & moonlight', [[
    092620 0B3D34 427966 061B18
    10362F 225546 17493D 21563F
    A9E988 E0FFC0 102D1B F0FFED
    B8DAC8 81AB97 F8D687 FFB3AA
]], {
    '.....g.....','....gbg....','.....g.....','aa.......aa',
    'abaa...aaba','aabba.abbaa','.aabbgbbaa.','..aaagaaa..',
    '....aga....','.....g.....','....ggg....',
})

add('jeuno', 'Jeuno', 'Orchid & pearl', [[
    241638 382152 7A5994 180F27
    34224B 584070 493160 51346A
    E7AEFF F9DFFF 321341 FFF6FF
    D4BDDF A590BE FFE09E FFADBF
]], {
    '.....w.....','....wbw....','.....w.....','..g..a..g..',
    '..a.aaa.a..','.aabbbbbaa.','.aw..b..wa.','aa...b...aa',
    'a..ggbgg..a','.....b.....','....bbb....',
})

add('chocobo', 'Chocobo', 'Sunflower & parchment', [[
    FFF3D2 F5D889 C49337 FFFFF0
    F9E7B8 EDC66F F1D488 F7D677
    804207 592C03 FFF6CF 39270E
    694921 765427 8A4202 8A1823
]], {
    '........aaa','......aabb.','.....aabba.','....abbbaa.',
    '...abbaa.a.','..aabaa.a..','..aba.aa...','.aa.aa.....',
    '..aa.......','.b.........','a..........',
})

add('shadowlord', 'Shadow Lord', 'Obsidian & amethyst', [[
    0D0A17 201331 67418A 08050F
    1D162C 422761 312047 43205D
    C89AFF EACFFF 180529 F8F3FF
    BFB1D9 9587AF FF9DD2 FF999F
]], {
    'a.........a','aa.......aa','aba.....aba','.aba...aba.',
    '.aabbbbbaa.','..baaaaab..','..a.ggg.a..','...a.g.a...',
    '...aabaa...','....aba....','.....b.....',
})

function themes.find(value)
    local id = value:lower():gsub('[^a-z0-9]', '')
    if id == 'reset' or id == 'default' then id = themes.default end
    return themes.by_id[id]
end

return themes
