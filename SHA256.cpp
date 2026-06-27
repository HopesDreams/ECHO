#include "SHA256.h"

SHA256::SHA256(QObject *parent)
    : QObject{parent}
{}

const uint32_t koeffizient[64] = {
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5,
    0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc,
    0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
    0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
    0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5,
    0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
};
const uint32_t hash[8] = {
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
};

inline uint32_t rotr(uint32_t x, uint32_t n) {
    return (x >> n) | (x << (32 - n));
}
inline uint32_t Ch(uint32_t x, uint32_t y, uint32_t z) {
    return (x & y) ^ ((~x) & z);
}
inline uint32_t Maj(uint32_t x, uint32_t y, uint32_t z) {
    return (x & y) ^ (x & z) ^ (y & z);
}
inline uint32_t Sigma0(uint32_t x) {
    return rotr(x, 2) ^ rotr(x, 13) ^ rotr(x, 22);
}
inline uint32_t Sigma1(uint32_t x) {
    return rotr(x, 6) ^ rotr(x, 11) ^ rotr(x, 25);
}
inline uint32_t sigma0(uint32_t x) {
    return rotr(x, 7) ^ rotr(x, 18) ^ (x >> 3);
}
inline uint32_t sigma1(uint32_t x) {
    return rotr(x, 17) ^ rotr(x, 19) ^ (x >> 10);
}

void processBlock(const uint8_t block[64], uint32_t H[8]) {
    uint32_t W[64];
    for (int t = 0; t < 16; ++t) {
        W[t] = ((uint32_t)block[4*t] << 24) | ((uint32_t)block[4*t+1] << 16)
        | ((uint32_t)block[4*t+2] << 8)  | block[4*t+3];
    }
    for (int t = 16; t < 64; ++t) {
        W[t] = sigma1(W[t-2]) + W[t-7] + sigma0(W[t-15]) + W[t-16];
    }
    uint32_t
        a = H[0], b = H[1], c = H[2], d = H[3],
        e = H[4], f = H[5], g = H[6], h = H[7];
    for (int t = 0; t < 64; ++t) {
        uint32_t T1 = h + Sigma1(e) + Ch(e, f, g) + koeffizient[t] + W[t];
        uint32_t T2 = Sigma0(a) + Maj(a, b, c);
        h = g;
        g = f;
        f = e;
        e = d + T1;
        d = c;
        c = b;
        b = a;
        a = T1 + T2;
    }
    H[0] += a;
    H[1] += b;
    H[2] += c;
    H[3] += d;
    H[4] += e;
    H[5] += f;
    H[6] += g;
    H[7] += h;
}

QString SHA256::getSHA256(const QString &text) {
    QByteArray data = text.toUtf8();
    uint32_t hs[8];
    for (int i = 0; i < 8; i++) hs[i] = hash[i];
    const uint8_t *input = (const uint8_t*)data.constData();
    size_t len = data.size();
    size_t pos = 0;
    while (len >= 64) {
        processBlock(input + pos, hs);
        pos += 64;
        len -= 64;
    }
    uint8_t buffer[128];
    size_t bufLen = 0;
    std::memcpy(buffer, input + pos, len);
    bufLen = len;
    buffer[bufLen++] = 0x80;
    size_t padLen = (bufLen < 56) ? (56 - bufLen) : (120 - bufLen);
    std::memset(buffer + bufLen, 0, padLen);
    bufLen += padLen;
    uint64_t bits = (uint64_t)data.size() * 8;
    for (int i = 7; i >= 0; --i) {
        buffer[bufLen++] = (bits >> (i * 8)) & 0xFF;
    }
    pos = 0;
    while (bufLen >= 64) {
        processBlock(buffer + pos, hs);
        pos += 64;
        bufLen -= 64;
    }
    QByteArray result(32, '\0');
    for (int i = 0; i < 8; ++i) {
        result[4*i]   = (hs[i] >> 24) & 0xFF;
        result[4*i+1] = (hs[i] >> 16) & 0xFF;
        result[4*i+2] = (hs[i] >> 8) & 0xFF;
        result[4*i+3] = hs[i] & 0xFF;
    }
    return result.toHex();
}

QString SHA256::stringXor(const QString &string1, const QString &string2) {
    QByteArray byteArray1 = string1.toUtf8();
    int size1 = byteArray1.size();
    QByteArray byteArray2 = string2.toUtf8();
    int size2 = byteArray2.size();
    if (!size1 || !size2) return QString();
    int maxSize = size1 > size2 ? size1 : size2;
    QByteArray result;
    for (int i = 0; i < maxSize; i++)
        result.append(byteArray1[i % size1] ^ byteArray2[i % size2]);
    return QString(result);
}