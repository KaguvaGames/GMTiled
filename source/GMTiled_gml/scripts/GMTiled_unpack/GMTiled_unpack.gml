// Unpacking of tile layers: zlib, gzip and Zstandard. Nothing in here is needed from outside.

/// @ignore Unpacks a buffer into a new one of `size` bytes, or gives back a text that says what is wrong.
function __tiled_unpack(b, kind, size) {
    var n = buffer_get_size(b), at, flags, r;
    if (kind == "zlib") {
        if (n < 6) return "the packed data is empty";
        if ((buffer_peek(b, 0, buffer_u8) mod 16) != 8 || (buffer_peek(b, 0, buffer_u8) * 256 + buffer_peek(b, 1, buffer_u8)) mod 31 != 0) return "the packed data is not zlib";
        // the game's own unpacking is much faster, but in browsers it may never come back from damaged data
        if (os_browser == browser_not_a_browser) {
            r = buffer_decompress(b);
            if (r >= 0) {
                if (buffer_get_size(r) >= size) return r;
                buffer_delete(r);
            }
        }
        r = __tiled_inflate(b, 2, n - 6, size);
        if (!is_string(r)) if (__tiled_adler(r, size) != __tiled_big(b, n - 4)) {
            buffer_delete(r);
            return "the packed data is damaged";
        }
        return r;
    }
    if (kind == "gzip") {
        if (n < 18) return "the packed data is empty";
        if (buffer_peek(b, 0, buffer_u8) != 31 || buffer_peek(b, 1, buffer_u8) != 139) return "the packed data is not gzip";
        flags = buffer_peek(b, 3, buffer_u8);
        at = 10;
        if ((flags div 4) mod 2 == 1) at += 2 + buffer_peek(b, 10, buffer_u8) + buffer_peek(b, 11, buffer_u8) * 256;
        if ((flags div 8) mod 2 == 1) {   // a name
            while (at < n && buffer_peek(b, at, buffer_u8) != 0) at++;
            at++;
        }
        if ((flags div 16) mod 2 == 1) {   // a comment
            while (at < n && buffer_peek(b, at, buffer_u8) != 0) at++;
            at++;
        }
        if ((flags div 2) mod 2 == 1) at += 2;
        if (at + 8 > n) return "the packed data ends too early";
        return __tiled_inflate(b, at, n - 8 - at, size);
    }
    if (kind == "zstd") return __tiled_zstd(b, size);
    return "tiles packed with \"" + kind + "\" are not known";
}

/// @ignore Four bytes, the largest part first.
function __tiled_big(b, at) {
    return ((buffer_peek(b, at, buffer_u8) * 256 + buffer_peek(b, at + 1, buffer_u8)) * 256 + buffer_peek(b, at + 2, buffer_u8)) * 256 + buffer_peek(b, at + 3, buffer_u8);
}

/// @ignore zlib's checksum of the first bytes.
function __tiled_adler(b, size) {
    var a = 1, c = 0, left = size, n;
    buffer_seek(b, buffer_seek_start, 0);
    while (left > 0) {
        n = min(left, 3800);
        repeat (n) {
            a += buffer_read(b, buffer_u8);
            c += a;
        }
        a = a mod 65521;
        c = c mod 65521;
        left -= n;
    }
    return c * 65536 + a;
}

// ---- deflate ----------------------------------------------------------------------------------------

/// @ignore A table for a set of Huffman codes: [bits, entries], each entry is symbol * 16 + length. undefined when the codes make no sense.
function __tiled_huffman(lengths, from, n) {
    var i, k, l, most = 0, count = array_create(16, 0), next = array_create(16, 0), code = 0, left = 1, c, r, size, t;
    for (i = 0; i < n; i++) {
        l = lengths[from + i];
        count[l] += 1;
    }
    count[0] = 0;
    for (l = 1; l < 16; l++) {
        if (count[l] > 0) most = l;
        left = left * 2 - count[l];
        if (left < 0) return undefined;
    }
    if (most == 0) return [0, [-1]];
    for (l = 1; l <= most; l++) {
        code = (code + count[l - 1]) * 2;
        next[l] = code;
    }
    size = 1;
    repeat (most) size *= 2;
    t = array_create(size, -1);
    for (i = 0; i < n; i++) {
        l = lengths[from + i];
        if (l == 0) continue;
        c = next[l];
        next[l] = c + 1;
        r = 0;
        k = 1;
        repeat (l) {
            r = r * 2 + (c mod 2);
            c = c div 2;
            k *= 2;
        }
        for (; r < size; r += k) t[r] = i * 16 + l;
    }
    return [most, t];
}

/// @ignore Unpacks "deflate" data. The game's own buffer_decompress only knows zlib's wrapping of it.
function __tiled_inflate(b, at, packed, size) {
    static len_base = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258];
    static len_more = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0];
    static dist_base = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577];
    static dist_more = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13];
    static order = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15];
    static fixed_len = undefined;
    static fixed_dist = undefined;
    var p2 = array_create(33, 1), i, k, n, v, e, o = 0, stop = at + packed, bb = 0, bn = 0, last = false, kind, lt, dt, lengths, ll, dd, s, far, bad = "", tl, td, bl, bd;
    for (i = 1; i < 33; i++) p2[i] = p2[i - 1] * 2;
    if (fixed_len == undefined) {
        lengths = array_create(288, 8);
        for (i = 144; i < 256; i++) lengths[i] = 9;
        for (i = 256; i < 280; i++) lengths[i] = 7;
        fixed_len = __tiled_huffman(lengths, 0, 288);
        fixed_dist = __tiled_huffman(array_create(30, 5), 0, 30);
    }
    // bb holds up to 35 bits: no div on it, which cuts to 32 bits in browsers
    var out = buffer_create(max(1, size), buffer_fixed, 1);
    while (!last && bad == "") {
        while (bn < 24 && at < stop) { bb += buffer_peek(b, at, buffer_u8) * p2[bn]; at += 1; bn += 8; }
        if (bn < 3) { bad = "ends too early"; break; }
        last = bb mod 2 == 1;
        kind = floor(bb / 2) mod 4;
        bb = floor(bb / 8);
        bn -= 3;
        if (kind == 0) {
            // plain bytes: give back the whole bytes that were taken in advance
            at -= bn div 8;
            bb = 0;
            bn = 0;
            if (at + 4 > stop) { bad = "ends too early"; break; }
            n = buffer_peek(b, at, buffer_u8) + buffer_peek(b, at + 1, buffer_u8) * 256;
            v = buffer_peek(b, at + 2, buffer_u8) + buffer_peek(b, at + 3, buffer_u8) * 256;
            at += 4;
            if (n + v != 65535 || at + n > stop || o + n > size) { bad = "has a damaged block"; break; }
            if (n > 0) buffer_copy(b, at, n, out, o);
            at += n;
            o += n;
            continue;
        }
        if (kind == 3) { bad = "has an unknown block"; break; }
        lt = fixed_len;
        dt = fixed_dist;
        if (kind == 2) {
            if (bn < 14) { bad = "ends too early"; break; }
            ll = bb mod 32 + 257;
            dd = floor(bb / 32) mod 32 + 1;
            n = floor(bb / 1024) mod 16 + 4;
            bb = floor(bb / 16384);
            bn -= 14;
            if (ll > 286 || dd > 30) { bad = "has damaged codes"; break; }
            lengths = array_create(19, 0);
            for (i = 0; i < n; i++) {
                while (bn < 24 && at < stop) { bb += buffer_peek(b, at, buffer_u8) * p2[bn]; at += 1; bn += 8; }
                k = order[i];
                lengths[k] = bb mod 8;
                bb = floor(bb / 8);
                bn -= 3;
            }
            lt = __tiled_huffman(lengths, 0, 19);
            if (bn < 0 || lt == undefined) { bad = "has damaged codes"; break; }
            if (lt[0] == 0) { bad = "has damaged codes"; break; }
            lengths = array_create(ll + dd, 0);
            bl = p2[lt[0]];
            tl = lt[1];
            i = 0;
            while (i < ll + dd) {
                while (bn < 24 && at < stop) { bb += buffer_peek(b, at, buffer_u8) * p2[bn]; at += 1; bn += 8; }
                e = tl[bb mod bl];
                if (e < 0) { bad = "has damaged codes"; break; }
                k = e mod 16;
                s = e div 16;
                bb = floor(bb / p2[k]);
                bn -= k;
                if (s < 16) {
                    lengths[i] = s;
                    i++;
                }
                else {
                    v = 0;
                    if (s == 16) {
                        if (i == 0) { bad = "has damaged codes"; break; }
                        v = lengths[i - 1];
                        n = 3 + bb mod 4;
                        k = 2;
                    }
                    else if (s == 17) { n = 3 + bb mod 8; k = 3; }
                    else { n = 11 + bb mod 128; k = 7; }
                    bb = floor(bb / p2[k]);
                    bn -= k;
                    if (i + n > ll + dd) { bad = "has damaged codes"; break; }
                    repeat (n) {
                        lengths[i] = v;
                        i++;
                    }
                }
                if (bn < 0) { bad = "ends too early"; break; }
            }
            if (bad != "") break;
            lt = __tiled_huffman(lengths, 0, ll);
            dt = __tiled_huffman(lengths, ll, dd);
            if (lt == undefined || dt == undefined) { bad = "has damaged codes"; break; }
            if (lt[0] == 0) { bad = "has damaged codes"; break; }
        }
        bl = p2[lt[0]];
        tl = lt[1];
        bd = p2[dt[0]];
        td = dt[1];
        while (true) {
            while (bn < 24 && at < stop) { bb += buffer_peek(b, at, buffer_u8) * p2[bn]; at += 1; bn += 8; }
            e = tl[bb mod bl];
            if (e < 0) { bad = "has a damaged code"; break; }
            k = e mod 16;
            s = e div 16;
            bb = floor(bb / p2[k]);
            bn -= k;
            if (bn < 0) { bad = "ends too early"; break; }
            if (s < 256) {
                if (o >= size) { bad = "is longer than it says"; break; }
                buffer_poke(out, o, buffer_u8, s);
                o++;
                continue;
            }
            if (s == 256) break;
            s -= 257;
            if (s > 28) { bad = "has a damaged code"; break; }
            k = len_more[s];
            n = len_base[s] + bb mod p2[k];
            bb = floor(bb / p2[k]);
            bn -= k;
            while (bn < 28 && at < stop) { bb += buffer_peek(b, at, buffer_u8) * p2[bn]; at += 1; bn += 8; }
            e = td[bb mod bd];
            if (e < 0) { bad = "has a damaged code"; break; }
            k = e mod 16;
            s = e div 16;
            bb = floor(bb / p2[k]);
            bn -= k;
            if (s > 29) { bad = "has a damaged code"; break; }
            k = dist_more[s];
            far = dist_base[s] + bb mod p2[k];
            bb = floor(bb / p2[k]);
            bn -= k;
            if (bn < 0) { bad = "ends too early"; break; }
            if (far > o) { bad = "points before its start"; break; }
            if (o + n > size) { bad = "is longer than it says"; break; }
            for (i = 0; i < n; i++) buffer_poke(out, o + i, buffer_u8, buffer_peek(out, o + i - far, buffer_u8));
            o += n;
        }
    }
    if (bad == "" && o != size) bad = "is shorter than it says";
    if (bad != "") {
        buffer_delete(out);
        return "the packed data " + bad;
    }
    return out;
}

// ---- Zstandard, after RFC 8878 -------------------------------------------------------------------------

/// @ignore `n` bits (up to 24) that start at bit `at` of the bytes behind `base`. Bits before the first one are 0.
function __tiled_bits(b, base, at, n) {
    if (n == 0) return 0;
    var shift = 0;
    if (at < 0) {
        shift = -at;
        n += at;
        at = 0;
        if (n <= 0) return 0;
    }
    var part = at mod 8, v = floor(buffer_peek(b, base + at div 8, buffer_u32) / power(2, part)) mod power(2, n);
    return shift > 0 ? v * power(2, shift) : v;
}

/// @ignore The place of the highest bit that is set.
function __tiled_high(v) {
    var r = -1;
    while (v >= 1) {
        v = floor(v / 2);
        r++;
    }
    return r;
}

/// @ignore Reads the description of a table (FSE) at a byte: [table, byte behind it], or undefined.
function __tiled_fse_read(b, at, stop, most) {
    var bit = 0, norm = [], bits, v, low, edge, p, i, r, accuracy = __tiled_bits(b, at, 0, 4) + 5;
    if (accuracy > most) return undefined;
    bit = 4;
    var left = power(2, accuracy);
    while (left > 0 && array_length(norm) < 256) {
        if (at + bit div 8 >= stop) return undefined;
        bits = __tiled_high(left + 1) + 1;
        v = __tiled_bits(b, at, bit, bits);
        bit += bits;
        low = power(2, bits - 1);
        edge = power(2, bits) - 1 - (left + 1);
        if (v mod low < edge) {
            bit--;
            v = v mod low;
        }
        else if (v >= low) v -= edge;
        p = v - 1;
        left -= abs(p);
        array_push(norm, p);
        if (p == 0) {
            do {
                r = __tiled_bits(b, at, bit, 2);
                bit += 2;
                for (i = 0; i < r; i++) array_push(norm, 0);
            }
            until (r != 3 || array_length(norm) > 256);
        }
    }
    if (left != 0) return undefined;
    r = __tiled_fse_build(norm, accuracy);
    return [r, at + (bit + 7) div 8];
}

/// @ignore A table from its counts: [accuracy, symbol of each state, bits, first next state].
function __tiled_fse_build(norm, accuracy) {
    var size = power(2, accuracy), sym = array_create(size, 0), nb = array_create(size, 0), next = array_create(size, 0), n = array_length(norm), count = array_create(n, 0), high = size, i, s, at = 0, step = size div 2 + size div 8 + 3;
    for (s = 0; s < n; s++) if (norm[s] == -1) {
        high--;
        sym[high] = s;
        count[s] = 1;
    }
    for (s = 0; s < n; s++) if (norm[s] > 0) {
        count[s] = norm[s];
        repeat (norm[s]) {
            sym[at] = s;
            at = (at + step) mod size;
            repeat (size) {
                if (at < high) break;
                at = (at + step) mod size;
            }
        }
    }
    for (i = 0; i < size; i++) {
        s = sym[i];
        nb[i] = accuracy - __tiled_high(count[s]);
        next[i] = count[s] * power(2, nb[i]) - size;
        count[s]++;
    }
    return [accuracy, sym, nb, next];
}

/// @ignore The place of the first bit of a stream that is read from its end.
function __tiled_back(b, at, n) {
    if (n < 1) return -1;
    var last = buffer_peek(b, at + n - 1, buffer_u8);
    if (last == 0) return -1;
    return n * 8 - 8 + __tiled_high(last);
}

/// @ignore Reads a Huffman table at a byte: [most bits, symbols, bits, byte behind it], or undefined.
function __tiled_zstd_tree(b, at, stop) {
    var head = buffer_peek(b, at, buffer_u8), w = [], i, n, r, t, off, s1, s2, sum = 0, most, left, k, size, sym, nb, from;
    at++;
    if (head >= 128) {
        n = head - 127;
        if (at + (n + 1) div 2 > stop) return undefined;
        for (i = 0; i < n; i++) {
            k = buffer_peek(b, at + i div 2, buffer_u8);
            array_push(w, i mod 2 == 0 ? k div 16 : k mod 16);
        }
        at += (n + 1) div 2;
    }
    else {
        if (head == 0 || at + head > stop) return undefined;
        r = __tiled_fse_read(b, at, at + head, 6);
        if (r == undefined) return undefined;
        t = r[0];
        from = r[1];
        off = __tiled_back(b, from, at + head - from);
        if (off < 0) return undefined;
        off -= t[0];
        s1 = __tiled_bits(b, from, off, t[0]);
        off -= t[0];
        s2 = __tiled_bits(b, from, off, t[0]);
        repeat (256) {
            array_push(w, t[1][s1]);
            k = t[2][s1];
            off -= k;
            s1 = t[3][s1] + __tiled_bits(b, from, off, k);
            if (off < 0) {
                array_push(w, t[1][s2]);
                break;
            }
            k = s1;   // the two states take turns
            s1 = s2;
            s2 = k;
        }
        at += head;
    }
    n = array_length(w);
    if (n > 255) return undefined;
    for (i = 0; i < n; i++) if (w[i] > 0) sum += power(2, w[i] - 1);
    if (sum == 0) return undefined;
    most = __tiled_high(sum) + 1;
    left = power(2, most) - sum;
    k = __tiled_high(left);
    if (left != power(2, k) || most > 12) return undefined;
    array_push(w, k + 1);
    size = power(2, most);
    sym = array_create(size, 0);
    nb = array_create(size, 0);
    k = 0;
    for (s1 = 1; s1 <= most; s1++) for (i = 0; i <= n; i++) if (w[i] == s1) repeat (power(2, s1 - 1)) {
        sym[k] = i;
        nb[k] = most + 1 - s1;
        k++;
    }
    return [most, sym, nb, at];
}

/// @ignore One stream of Huffman codes. False when it is damaged.
function __tiled_zstd_huffman(b, at, n, tree, out, from, count) {
    var most = tree[0], sym = tree[1], nb = tree[2], size = power(2, most), off = __tiled_back(b, at, n), s, k;
    if (off < 0) return false;
    off -= most;
    s = __tiled_bits(b, at, off, most);
    repeat (count) {
        if (off <= -most) return false;
        buffer_poke(out, from, buffer_u8, sym[s]);
        from++;
        k = nb[s];
        off -= k;
        s = (s * power(2, k)) mod size + __tiled_bits(b, at, off, k);
    }
    return off == -most;
}

/// @ignore Unpacks Zstandard data into a new buffer of `size` bytes, or gives back a text that says what is wrong.
function __tiled_zstd(packed, size) {
    static ll_base = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 18, 20, 22, 24, 28, 32, 40, 48, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536];
    static ll_bits = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3, 4, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16];
    static ml_base = [3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 37, 39, 41, 43, 47, 51, 59, 67, 83, 99, 131, 259, 515, 1027, 2051, 4099, 8195, 16387, 32771, 65539];
    static ml_bits = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3, 4, 4, 5, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16];
    static ll_usual = [4, 3, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 3, 2, 1, 1, 1, 1, 1, -1, -1, -1, -1];
    static of_usual = [1, 1, 1, 1, 1, 1, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1];
    static ml_usual = [1, 4, 3, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1, -1, -1];
    var total = buffer_get_size(packed), b = buffer_create(total + 8, buffer_fixed, 1), out = buffer_create(max(1, size), buffer_fixed, 1), lit = -1;
    buffer_fill(b, 0, buffer_u8, 0, total + 8);
    buffer_copy(packed, 0, total, b, 0);
    var bad = "", at = 4, o = 0, head, last = false, kind, n, stop, tree = undefined, tables = [undefined, undefined, undefined], rep = [1, 4, 8];
    var form, count, len, streams, p, i, k, want, seqs, modes, m, r, t, off, st, lt, ot, mt, off_v, ml, ll, far, lp, sizes, each;
    if (total < 6 || buffer_peek(b, 0, buffer_u32) != 4247762216) bad = "is not Zstandard";
    else {
        head = buffer_peek(b, at, buffer_u8);
        at++;
        if ((head div 32) mod 2 == 0) at++;
        k = head mod 4;
        at += k == 3 ? 4 : k;
        k = head div 64;
        if (k == 0) at += (head div 32) mod 2;
        else at += power(2, k);
    }
    while (!last && bad == "") {
        if (at + 3 > total) { bad = "ends too early"; break; }
        n = __tiled_bits(b, at, 0, 24);
        at += 3;
        last = n mod 2 == 1;
        kind = (n div 2) mod 4;
        n = n div 8;
        if (kind == 0) {
            if (at + n > total || o + n > size) { bad = "has a damaged block"; break; }
            if (n > 0) buffer_copy(b, at, n, out, o);
            at += n;
            o += n;
            continue;
        }
        if (kind == 1) {
            if (at >= total || o + n > size) { bad = "has a damaged block"; break; }
            if (n > 0) buffer_fill(out, o, buffer_u8, buffer_peek(b, at, buffer_u8), n);
            at++;
            o += n;
            continue;
        }
        stop = at + n;
        if (kind == 3 || stop > total || n < 2) { bad = "has a damaged block"; break; }
        // the bytes that are copied as they are
        head = buffer_peek(b, at, buffer_u8);
        kind = head mod 4;
        form = (head div 4) mod 4;
        streams = 1;
        len = 0;
        if (kind < 2) {
            if (form mod 2 == 0) { count = head div 8; at++; }
            else if (form == 1) { count = __tiled_bits(b, at, 4, 12); at += 2; }
            else { count = __tiled_bits(b, at, 4, 20); at += 3; }
        }
        else {
            if (form > 0) streams = 4;
            k = form < 2 ? 10 : (form == 2 ? 14 : 18);
            count = __tiled_bits(b, at, 4, k);
            len = __tiled_bits(b, at, 4 + k, k);
            at += form < 2 ? 3 : (form == 2 ? 4 : 5);
        }
        if (count > 131072) { bad = "has a damaged block"; break; }
        if (lit >= 0) buffer_delete(lit);
        lit = buffer_create(max(1, count), buffer_fixed, 1);
        if (kind == 0) {
            if (at + count > stop) { bad = "has a damaged block"; break; }
            if (count > 0) buffer_copy(b, at, count, lit, 0);
            at += count;
        }
        else if (kind == 1) {
            if (count > 0) buffer_fill(lit, 0, buffer_u8, buffer_peek(b, at, buffer_u8), count);
            at++;
        }
        else {
            p = at;
            at += len;
            if (at > stop) { bad = "has a damaged block"; break; }
            if (kind == 2) {
                tree = __tiled_zstd_tree(b, p, at);
                if (tree == undefined) { bad = "has damaged codes"; break; }
                p = tree[3];
            }
            if (tree == undefined) { bad = "has damaged codes"; break; }
            if (streams == 1) {
                if (!__tiled_zstd_huffman(b, p, at - p, tree, lit, 0, count)) bad = "has damaged codes";
            }
            else {
                sizes = [buffer_peek(b, p, buffer_u16), buffer_peek(b, p + 2, buffer_u16), buffer_peek(b, p + 4, buffer_u16), 0];
                p += 6;
                sizes[3] = at - p - sizes[0] - sizes[1] - sizes[2];
                each = (count + 3) div 4;
                if (sizes[3] < 1 || count - 3 * each < 0) { bad = "has damaged codes"; break; }
                for (i = 0; i < 4; i++) {
                    if (!__tiled_zstd_huffman(b, p, sizes[i], tree, lit, i * each, i < 3 ? each : count - 3 * each)) { bad = "has damaged codes"; break; }
                    p += sizes[i];
                }
            }
            if (bad != "") break;
        }
        // the steps that copy and repeat
        lp = 0;
        if (at >= stop) { bad = "has a damaged block"; break; }
        seqs = buffer_peek(b, at, buffer_u8);
        at++;
        if (seqs == 255) { seqs = buffer_peek(b, at, buffer_u16) + 32512; at += 2; }
        else if (seqs > 127) { seqs = (seqs - 128) * 256 + buffer_peek(b, at, buffer_u8); at++; }
        if (seqs > 0) {
            modes = buffer_peek(b, at, buffer_u8);
            at++;
            for (i = 0; i < 3; i++) {   // lengths of copies, distances, lengths of repeats
                m = i == 0 ? modes div 64 : (i == 1 ? (modes div 16) mod 4 : (modes div 4) mod 4);
                if (m == 0) tables[i] = i == 0 ? __tiled_fse_build(ll_usual, 6) : (i == 1 ? __tiled_fse_build(of_usual, 5) : __tiled_fse_build(ml_usual, 6));
                else if (m == 1) {
                    tables[i] = [0, [buffer_peek(b, at, buffer_u8)], [0], [0]];
                    at++;
                }
                else if (m == 2) {
                    r = __tiled_fse_read(b, at, stop, i == 1 ? 8 : 9);
                    if (r == undefined) { bad = "has a damaged table"; break; }
                    tables[i] = r[0];
                    at = r[1];
                }
                else if (tables[i] == undefined) { bad = "has a damaged table"; break; }
            }
            if (bad != "") break;
            off = __tiled_back(b, at, stop - at);
            if (off < 0) { bad = "has damaged codes"; break; }
            lt = tables[0];
            ot = tables[1];
            mt = tables[2];
            st = [0, 0, 0];
            for (i = 0; i < 3; i++) {
                off -= tables[i][0];
                st[i] = __tiled_bits(b, at, off, tables[i][0]);
            }
            for (i = 0; i < seqs; i++) {
                k = ot[1][st[1]];
                if (k > 24 || lt[1][st[0]] > 35 || mt[1][st[2]] > 52) { bad = "has damaged codes"; break; }
                off -= k;
                off_v = power(2, k) + __tiled_bits(b, at, off, k);
                m = mt[1][st[2]];
                off -= ml_bits[m];
                ml = ml_base[m] + __tiled_bits(b, at, off, ml_bits[m]);
                m = lt[1][st[0]];
                off -= ll_bits[m];
                ll = ll_base[m] + __tiled_bits(b, at, off, ll_bits[m]);
                if (i < seqs - 1) {
                    k = lt[2][st[0]];
                    off -= k;
                    st[0] = lt[3][st[0]] + __tiled_bits(b, at, off, k);
                    k = mt[2][st[2]];
                    off -= k;
                    st[2] = mt[3][st[2]] + __tiled_bits(b, at, off, k);
                    k = ot[2][st[1]];
                    off -= k;
                    st[1] = ot[3][st[1]] + __tiled_bits(b, at, off, k);
                }
                if (off < 0) { bad = "ends too early"; break; }
                if (off_v > 3) {
                    far = off_v - 3;
                    rep = [far, rep[0], rep[1]];
                }
                else {
                    k = off_v + (ll == 0 ? 1 : 0);
                    if (k == 1) far = rep[0];
                    else if (k == 2) { far = rep[1]; rep = [far, rep[0], rep[2]]; }
                    else {
                        far = k == 3 ? rep[2] : rep[0] - 1;
                        rep = [far, rep[0], rep[1]];
                    }
                }
                if (lp + ll > count || o + ll + ml > size || far < 1 || far > o + ll) { bad = "points outside"; break; }
                if (ll > 0) buffer_copy(lit, lp, ll, out, o);
                lp += ll;
                o += ll;
                for (k = 0; k < ml; k++) buffer_poke(out, o + k, buffer_u8, buffer_peek(out, o + k - far, buffer_u8));
                o += ml;
            }
            if (bad != "") break;
        }
        n = count - lp;
        if (o + n > size) { bad = "is longer than it says"; break; }
        if (n > 0) buffer_copy(lit, lp, n, out, o);
        o += n;
        at = stop;
    }
    if (bad == "" && o != size) bad = "is shorter than it says";
    if (lit >= 0) buffer_delete(lit);
    buffer_delete(b);
    if (bad != "") {
        buffer_delete(out);
        return "the packed data " + bad;
    }
    return out;
}
