--!nocheck
-- Paints the simulated GUI as an HTML page (absolute boxes in paint order) so a browser can screenshot it.
-- Covers what the hub uses: colours and transparency, UICorner, UIStroke, UIGradient (background, text and stroke),
-- text alignment, wrapping, truncation, rich text colours, placeholders, clipping, scroll bars and images (placeholder).
local Sim = ...
local D = Sim.D
local R = {}
Sim.render = R

local function prop(i, k) return Sim.getProp(i, k) end
local function cls(i) return D[i] and D[i].className end
local function isA(i, c) return D[i] and D[i].info.isA[c] end
local function kids(i) return D[i] and D[i].children or {} end
local function childOf(i, c)
    for _, k in ipairs(kids(i)) do if cls(k) == c then return k end end
    return nil
end
local function esc(s)
    s = string.gsub(tostring(s), "&", "&amp;")
    s = string.gsub(s, "<", "&lt;")
    s = string.gsub(s, ">", "&gt;")
    return s
end
local function rgba(c, t)
    return string.format("rgba(%d,%d,%d,%.3f)", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5), 1 - (t or 0))
end
local function mul(a, b) return { R = a.R * b.R, G = a.G * b.G, B = a.B * b.B } end
local function seqStops(grad, base, trans, shift)
    shift = shift or 0
    local cs = prop(grad, "Color")
    local ts = prop(grad, "Transparency")
    local kps = cs.Keypoints
    local out = {}
    local function alphaAt(x)
        if not ts then return 0 end
        local tk = ts.Keypoints
        for i = 1, #tk - 1 do
            local a, b = tk[i], tk[i + 1]
            if x >= a.Time and x <= b.Time then
                local f = (b.Time - a.Time) > 0 and (x - a.Time) / (b.Time - a.Time) or 0
                return a.Value + (b.Value - a.Value) * f
            end
        end
        return tk[#tk].Value
    end
    -- sample both sequences at their keypoint times
    local times = {}
    for _, k in ipairs(kps) do times[#times + 1] = k.Time end
    if ts then for _, k in ipairs(ts.Keypoints) do times[#times + 1] = k.Time end end
    table.sort(times)
    local function colorAt(x)
        for i = 1, #kps - 1 do
            local a, b = kps[i], kps[i + 1]
            if x >= a.Time and x <= b.Time then
                local f = (b.Time - a.Time) > 0 and (x - a.Time) / (b.Time - a.Time) or 0
                return { R = a.Value.R + (b.Value.R - a.Value.R) * f, G = a.Value.G + (b.Value.G - a.Value.G) * f, B = a.Value.B + (b.Value.B - a.Value.B) * f }
            end
        end
        return kps[#kps].Value
    end
    local last
    for _, x in ipairs(times) do
        if x ~= last then
            last = x
            local c = colorAt(x)
            if base then c = mul(c, base) end
            local a = 1 - (1 - (trans or 0)) * (1 - alphaAt(x))
            out[#out + 1] = string.format("%s %.1f%%", rgba(c, a), (x + shift) * 100)
        end
    end
    return table.concat(out, ", ")
end
local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local b64cache = {}
local function base64(data)
    if b64cache[data] then return b64cache[data] end
    local out = {}
    for i = 1, #data, 3 do
        local a, b, c = string.byte(data, i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local function ch(k) return string.sub(b64chars, k + 1, k + 1) end
        out[#out + 1] = ch(n // 262144) .. ch(n // 4096 % 64) .. (b and ch(n // 64 % 64) or "=") .. (c and ch(n % 64) or "=")
    end
    local s = table.concat(out)
    b64cache[data] = s
    return s
end
local function pngSize(data)
    local a, b, c, d, e, f, g, h = string.byte(data, 17, 24)
    return a * 16777216 + b * 65536 + c * 256 + d, e * 16777216 + f * 65536 + g * 256 + h
end
local function gradCss(grad, base, trans)
    local rot = prop(grad, "Rotation") or 0
    -- Offset moves the gradient in the element's scale space; project it on the gradient's direction
    local off = prop(grad, "Offset")
    local shift = 0
    if off then shift = off.X * math.cos(math.rad(rot)) + off.Y * math.sin(math.rad(rot)) end
    return string.format("linear-gradient(%.1fdeg, %s)", 90 + rot, seqStops(grad, base, trans, shift))
end
local function enabledGrad(i)
    local g = childOf(i, "UIGradient")
    if g and prop(g, "Enabled") ~= false then return g end
    return nil
end

-- { family, weight, line height in em }: TextSize is the line height, so the CSS font size is TextSize / line
local fonts = {
    GothamBlack = { "Montserrat", 900, 1.219 }, GothamBold = { "Montserrat", 700, 1.219 }, GothamMedium = { "Montserrat", 500, 1.219 }, Gotham = { "Montserrat", 400, 1.219 },
    GothamSemibold = { "Montserrat", 600, 1.219 }, SourceSans = { "Inter", 400, 1.25 }, SourceSansBold = { "Inter", 700, 1.25 }, Code = { "Inconsolata", 400, 1.049 },
    RobotoMono = { "Inconsolata", 400, 1.049 }, Arcade = { "Inconsolata", 700, 1.049 },
}
-- fonts=<folder with montserrat-latin-<weight>-normal.woff2 and inconsolata-latin-400-normal.woff2>; without it installed fonts are used
local function fontFaces()
    local dir = Sim.options.fonts
    if not dir then return "" end
    local out = {}
    for _, w in ipairs({ 400, 500, 600, 700, 900 }) do
        out[#out + 1] = string.format("@font-face{font-family:Montserrat;font-weight:%d;src:url(file://%s/montserrat-latin-%d-normal.woff2);}", w, dir, w)
    end
    out[#out + 1] = string.format("@font-face{font-family:Inconsolata;src:url(file://%s/inconsolata-latin-400-normal.woff2);}", dir)
    return table.concat(out)
end
local function richToHtml(text, baseColor)
    -- only <font color="#rrggbb">...</font> and escaped entities are produced by the hub's rich text
    local out = {}
    local pos = 1
    while true do
        local s, e, col, inner = string.find(text, '<font color="(#%x%x%x%x%x%x)">(.-)</font>', pos)
        if not s then
            out[#out + 1] = string.sub(text, pos)
            break
        end
        out[#out + 1] = string.sub(text, pos, s - 1)
        out[#out + 1] = '<span style="color:' .. col .. '">' .. inner .. "</span>"
        pos = e + 1
    end
    return table.concat(out)
end

function R.html(opts)
    opts = opts or {}
    if Sim.layoutDirty then Sim.recomputeLayout() end
    local vp = Sim.viewport
    local list = Sim.paintList()
    local out = {}
    local function w(s) out[#out + 1] = s end
    w('<!DOCTYPE html><html><head><meta charset="utf-8"><style>')
    w('html,body{margin:0;padding:0;}')
    w(fontFaces())
    w(string.format('#screen{position:relative;width:%dpx;height:%dpx;overflow:hidden;font-family:Inter,"Noto Color Emoji",sans-serif;', vp.X, vp.Y))
    w(opts.backdrop or 'background:radial-gradient(ellipse at 30% 20%,#6fb6e8 0%,#3d7fb5 35%,#1d4e7a 60%,#123352 100%);')
    w('}')
    w('.b{position:absolute;box-sizing:border-box;}')
    w('.t{position:absolute;inset:0;display:flex;box-sizing:border-box;overflow:hidden;}')
    w('.t span.x{display:block;max-width:100%;}')
    w('</style></head><body><div id="screen">')
    if opts.scene then
        -- a Lighting BlurEffect blurs the 3D view (the painted scene) but never the GUI
        local blur = 0
        local lighting = Sim.game and Sim.game:FindFirstChildOfClass("Lighting")
        if lighting then
            for _, k in ipairs(kids(lighting)) do
                if cls(k) == "BlurEffect" and prop(k, "Enabled") ~= false then blur = math.max(blur, prop(k, "Size") or 0) end
            end
        end
        if blur > 0.05 then
            w(string.format('<div style="position:absolute;inset:-24px;filter:blur(%.1fpx);">%s</div>', blur * 0.5, opts.scene))
        else
            w(opts.scene)
        end
    end
    -- one CSS class per image file, so a sprite sheet used by hundreds of labels is embedded once
    local imgClass, imgCount = {}, 0
    for _, e in ipairs(list) do
        if isA(e.inst, "ImageLabel") or isA(e.inst, "ImageButton") then
            local data, file = Sim.imageFile(prop(e.inst, "Image"))
            if data and not imgClass[file] and Sim.options.art ~= "fail" then
                imgCount += 1
                imgClass[file] = "img" .. imgCount
                local uri = "url(data:image/png;base64," .. base64(data) .. ")"
                w(string.format("<style>.%s{-webkit-mask-image:%s;mask-image:%s;-webkit-mask-repeat:no-repeat;} .%ss{-webkit-mask-box-image-source:%s;}</style>",
                    imgClass[file], uri, uri, imgClass[file], uri))
            end
        end
    end
    local function paintOne(e)
        local inst, r = e.inst, e.rect
        local c = cls(inst)
        local scale = r.scale or 1
        local styles = { string.format("left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;", r.x, r.y, r.w, r.h) }
        local function st(s) styles[#styles + 1] = s end
        if r.clip then
            local cl = r.clip
            local top, left = math.max(0, cl.y - r.y), math.max(0, cl.x - r.x)
            local bottom, right = math.max(0, (r.y + r.h) - (cl.y + cl.h)), math.max(0, (r.x + r.w) - (cl.x + cl.w))
            if top > 0 or left > 0 or bottom > 0 or right > 0 then
                if top >= r.h or left >= r.w or bottom >= r.h or right >= r.w then return end
                st(string.format("clip-path:inset(%.1fpx %.1fpx %.1fpx %.1fpx);", top, right, bottom, left))
            end
        end
        local rot = prop(inst, "Rotation") or 0
        if rot ~= 0 then st(string.format("transform:rotate(%.2fdeg);", rot)) end
        local radius = 0
        local uc = childOf(inst, "UICorner")
        if uc then
            local cr = prop(uc, "CornerRadius")
            radius = cr.Offset * scale + cr.Scale * math.min(r.w, r.h)
            radius = math.min(radius, math.min(r.w, r.h) / 2)
            st(string.format("border-radius:%.1fpx;", radius))
        end
        local grad = enabledGrad(inst)
        local isText = isA(inst, "TextLabel") or isA(inst, "TextButton") or isA(inst, "TextBox")
        local bt = prop(inst, "BackgroundTransparency") or 1
        local inner = ""
        if bt < 0.999 then
            local bg = prop(inst, "BackgroundColor3")
            if grad then st("background:" .. gradCss(grad, bg, bt) .. ";") else st("background:" .. rgba(bg, bt) .. ";") end
        end
        -- strokes on the border
        for _, k in ipairs(kids(inst)) do
            if cls(k) == "UIStroke" and prop(k, "Enabled") ~= false then
                local mode = prop(k, "ApplyStrokeMode").Name
                if mode == "Border" or not isText then
                    local th = (prop(k, "Thickness") or 1) * scale
                    local sg = enabledGrad(k)
                    if sg then
                        inner = inner .. string.format('<div style="position:absolute;inset:%.1fpx;border-radius:%.1fpx;padding:%.1fpx;background:%s;-webkit-mask:linear-gradient(#000 0 0) content-box,linear-gradient(#000 0 0);-webkit-mask-composite:xor;mask-composite:exclude;pointer-events:none;"></div>',
                            -th, radius + th, th, gradCss(sg, prop(k, "Color"), prop(k, "Transparency")))
                    else
                        st(string.format("box-shadow:0 0 0 %.1fpx %s;", th, rgba(prop(k, "Color"), prop(k, "Transparency"))))
                    end
                end
            end
        end
        if isA(inst, "ScrollingFrame") then
            local cw, ch = r.canvasW or r.w, r.canvasH or r.h
            local thick = (prop(inst, "ScrollBarThickness") or 0) * scale
            if ch > r.h + 1 and thick > 0 then
                local cp = prop(inst, "CanvasPosition")
                local frac = r.h / ch
                local th = math.max(r.h * frac, 16)
                local ty = cp.Y * Sim.canvasUnit(scale) / math.max(ch - r.h, 1) * (r.h - th)
                inner = inner .. string.format('<div style="position:absolute;right:0;top:%.1fpx;width:%.1fpx;height:%.1fpx;border-radius:%.1fpx;background:%s;"></div>',
                    ty, thick, th, thick / 2, rgba(prop(inst, "ScrollBarImageColor3"), prop(inst, "ScrollBarImageTransparency")))
            end
        end
        if isA(inst, "ImageLabel") or isA(inst, "ImageButton") then
            local img = tostring(prop(inst, "Image") or "")
            local it = prop(inst, "ImageTransparency") or 0
            if string.find(img, "AvatarHeadShot", 1, true) and it < 0.999 then
                inner = inner .. string.format('<div style="position:absolute;inset:0;border-radius:inherit;opacity:%.3f;background:radial-gradient(circle at 50%% 38%%,#f2c9a0 0 22%%,transparent 23%%),radial-gradient(ellipse at 50%% 100%%,#5b8bd9 0 45%%,transparent 46%%),linear-gradient(#cfe3ff,#9fc3f2);"></div>', 1 - it)
            end
        end
        if (isA(inst, "ImageLabel") or isA(inst, "ImageButton")) and (prop(inst, "ImageTransparency") or 0) < 0.999 then
            -- workspace images: the PNG is the mask, ImageColor3 (or a UIGradient) the paint; the hub's art is all white
            local data, file = Sim.imageFile(prop(inst, "Image"))
            local class = data and imgClass[file]
            if class then
                local iw, ih = pngSize(data)
                local color, it = prop(inst, "ImageColor3"), prop(inst, "ImageTransparency") or 0
                local paint = grad and gradCss(grad, color, it) or rgba(color, it)
                local ro, rs = prop(inst, "ImageRectOffset"), prop(inst, "ImageRectSize")
                local sw, sh = (rs.X > 0) and rs.X or iw, (rs.Y > 0) and rs.Y or ih
                if prop(inst, "ScaleType").Name == "Slice" then
                    local sc = prop(inst, "SliceCenter")
                    local k = (prop(inst, "SliceScale") or 1) * scale
                    local l, t, rr, b = sc.Min.X, sc.Min.Y, iw - sc.Max.X, ih - sc.Max.Y
                    inner = inner .. string.format('<div class="%ss" style="position:absolute;inset:0;background:%s;-webkit-mask-box-image-slice:%d %d %d %d fill;-webkit-mask-box-image-width:%.1fpx %.1fpx %.1fpx %.1fpx;-webkit-mask-box-image-repeat:stretch;"></div>',
                        class, paint, t, rr, b, l, t * k, rr * k, b * k, l * k)
                else
                    local kx, ky = r.w / sw, r.h / sh
                    inner = inner .. string.format('<div class="%s" style="position:absolute;inset:0;background:%s;-webkit-mask-size:%.2fpx %.2fpx;-webkit-mask-position:%.2fpx %.2fpx;"></div>',
                        class, paint, iw * kx, ih * ky, -ro.X * kx, -ro.Y * ky)
                end
            end
        end
        if isText then
            local text = prop(inst, "Text") or ""
            local color, tt = prop(inst, "TextColor3"), prop(inst, "TextTransparency") or 0
            local placeholder = false
            if isA(inst, "TextBox") and text == "" then
                text = prop(inst, "PlaceholderText") or ""
                color = prop(inst, "PlaceholderColor3")
                placeholder = true
            end
            if text ~= "" and tt < 0.999 then
                local fontName = prop(inst, "Font").Name
                local f = fonts[fontName] or { "Inter", 400, 1.2 }
                local size = (prop(inst, "TextSize") or 14) * scale
                local xa, ya = prop(inst, "TextXAlignment").Name, prop(inst, "TextYAlignment").Name
                local wrapped = prop(inst, "TextWrapped")
                local trunc = prop(inst, "TextTruncate").Name == "AtEnd"
                local jx = (xa == "Left" and "flex-start") or (xa == "Right" and "flex-end") or "center"
                local jy = (ya == "Top" and "flex-start") or (ya == "Bottom" and "flex-end") or "center"
                local pad = ""
                local up = childOf(inst, "UIPadding")
                if up then
                    local function px(u, ref) return u.Offset * scale + u.Scale * ref end
                    pad = string.format("padding:%.1fpx %.1fpx %.1fpx %.1fpx;", px(prop(up, "PaddingTop"), r.h), px(prop(up, "PaddingRight"), r.w),
                        px(prop(up, "PaddingBottom"), r.h), px(prop(up, "PaddingLeft"), r.w))
                end
                local body
                if prop(inst, "RichText") and not placeholder then body = richToHtml(text) else body = esc(text) end
                body = string.gsub(body, "\n", "<br>")
                local textStyle = string.format("font-family:'%s','Montserrat','Inter','Noto Color Emoji',sans-serif;font-weight:%d;font-size:%.2fpx;line-height:%.2fpx;color:%s;text-align:%s;",
                    f[1], f[2], size / f[3], size, rgba(color, tt), string.lower(xa == "Center" and "center" or xa))
                if grad then
                    -- a UIGradient colours the text of its label as well, over the width of the whole label
                    textStyle = textStyle .. "width:100%;background:" .. gradCss(grad, color, tt) .. ";-webkit-background-clip:text;background-clip:text;color:transparent;"
                end
                if wrapped then
                    textStyle = textStyle .. "white-space:pre-wrap;overflow-wrap:anywhere;"
                else
                    textStyle = textStyle .. "white-space:pre;"
                end
                if trunc then textStyle = textStyle .. "overflow:hidden;text-overflow:ellipsis;" end
                -- Roblox does not clip text to its label unless it is truncated
                inner = inner .. string.format('<div class="t" style="justify-content:%s;align-items:%s;%s%s"><span class="x" style="%s">%s</span></div>',
                    jx, jy, pad, (trunc or (isA(inst, "TextBox") and prop(inst, "ClipsDescendants"))) and "" or "overflow:visible;", textStyle, body)
            end
        end
        w('<div class="b" style="' .. table.concat(styles) .. '">' .. inner .. "</div>")
    end
    for _, e in ipairs(list) do paintOne(e) end
    if opts.overlay then w(opts.overlay) end
    w("</div></body></html>")
    return table.concat(out)
end

function R.save(path, opts)
    local html = R.html(opts)
    __host.writefile(path, html)
    return #html
end

return R
