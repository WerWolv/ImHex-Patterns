#pragma once

import hex.impl.imhex_check;

import std.mem;

/*!
    Library to allow decoding of more complex values
*/

namespace auto hex::dec {

    /**
        Demangles a mangled name into a human readable name
        @param mangled_name The mangled name
        @return The demangled name
    */
    fn demangle(str mangled_name) {
        return builtin::hex::dec::demangle(mangled_name);
    };


    /**
        Decompresses the bytes of a pattern into a section using the zlib algorithm
        @param pattern The pattern whose bytes should be decompressed
        @param section The section to decompress the data into
        @param window_size The window size passed to zlib
        @return A value representing either the number of bytes decompressed or an error code from zlib
    */
    fn zlib_decompress(ref auto pattern, std::mem::Section section, u64 window_size = 0) {
        return builtin::hex::dec::zlib_decompress(pattern, section, window_size);
    };

    /**
        Decompresses the bytes of a pattern into a section using the bzip algorithm
        @param pattern The pattern whose bytes should be decompressed
        @param section The section to decompress the data into
        @return true if successful, false otherwise
    */
    fn bzip_decompress(ref auto pattern, std::mem::Section section) {
        return builtin::hex::dec::bzip_decompress(pattern, section);
    };

    /**
        Decompresses the bytes of a pattern into a section using the LZMA algorithm
        @param pattern The pattern whose bytes should be decompressed
        @param section The section to decompress the data into
        @return true if successful, false otherwise
    */
    fn lzma_decompress(ref auto pattern, std::mem::Section section) {
        return builtin::hex::dec::lzma_decompress(pattern, section);
    };

    /**
        Decompresses the bytes of a pattern into a section using the zstd algorithm
        @param pattern The pattern whose bytes should be decompressed
        @param section The section to decompress the data into
        @return true if successful, false otherwise
    */
    fn zstd_decompress(ref auto pattern, std::mem::Section section) {
        return builtin::hex::dec::zstd_decompress(pattern, section);
    };

    /**
        Decompresses the bytes of a pattern into a section using the lz4 algorithm
        @param pattern The pattern whose bytes should be decompressed
        @param section The section to decompress the data into
        @param frame Whether the data is framed or not
        @return true if successful, false otherwise
    */
    fn lz4_decompress(ref auto pattern, std::mem::Section section, bool frame = true) {
        return builtin::hex::dec::lz4_decompress(pattern, section, frame);
    };

    /**
        Decompresses the bytes of a pattern into a section using the LZF algorithm.
        The original algorithm implementation can be found at http://software.schmorp.de/pkg/liblzf.html (use the Wayback Machine if the link is currently unavailable).
        @param pattern The pattern whose bytes should be decompressed
        @param section The section to decompress the data into
        @return The number of bytes read from the input if successful, 0 otherwise
    */
    fn lzf_decompress(ref auto pattern, std::mem::Section section) {
        return builtin::hex::dec::lzf_decompress(pattern, section);
    };

    /**
        Decompresses the bytes of a pattern into a section using the PKWARE Data Compression Library (DCL) "implode" algorithm, as blast.c in zlib's contrib folder does
        @param pattern The pattern whose bytes should be decompressed
        @param section The section to decompress the data into
        @return The number of bytes read from the input. Data decoded before an error is kept
    */
    fn dcl_decompress(ref auto pattern, std::mem::Section section) {
        return builtin::hex::dec::dcl_decompress(pattern, section);
    };

    /**
        Decodes a byte sequence into a string using a custom Thingy encoding definition
        @param bytes The bytes to decode
        @param encoding A string containing a Thingy encoding definition, e.g. as loaded through std::file
        @return The decoded string
    */
    fn decode(auto bytes, str encoding) {
        return builtin::hex::dec::decode(bytes, encoding);
    };

    /**
        Encodes a string into a byte sequence using a custom Thingy encoding definition.
        Throws an error if the encoding is ambiguous (multiple byte sequences decoding to the
        same value, or one decoded value being a prefix of another one), or if the string
        contains a character sequence that has no representation in the given encoding.
        @param string The string to encode
        @param encoding A string containing a Thingy encoding definition, e.g. as loaded through std::file
        @return A string containing the raw encoded bytes (not necessarily valid text)
    */
    fn encode(str string, str encoding) {
        return builtin::hex::dec::encode(string, encoding);
    };

}