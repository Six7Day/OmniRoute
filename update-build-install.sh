#!/bin/bash

# หยุดการทำงานทันทีถ้ามีคำสั่งไหนเกิด Error
set -e

echo "🚀 เริ่มกระบวนการ อัปเดต, Build และ Install OmniRoute..."

# 1. ดึงโค้ดใหม่จาก upstream และ Rebase ทับด้วยโค้ดของคุณ
echo "🔄 [1/4] กำลังดึงข้อมูลล่าสุดจาก upstream/main และ Rebase..."

# จัดการไฟล์ auto-generated ที่มักจะรบกวนการ rebase
git restore .source/browser.ts .source/server.ts 2>/dev/null || true
git checkout electron/package-lock.json 2>/dev/null || true

# เซฟโค้ดที่คุณแก้ค้างไว้ชั่วคราว (รวมถึงไฟล์ใหม่ที่ยังไม่เข้า git)
STASH_MSG="auto-stash-$(date +%s)"
git stash push -u -m "$STASH_MSG" >/dev/null 2>&1 || true

git fetch upstream
git rebase upstream/main

# นำโค้ดที่เซฟไว้กลับมาคืนที่เดิม
if git stash list | grep -q "$STASH_MSG"; then
    echo "🔄 กำลังคืนค่าโค้ดที่คุณเพิ่งแก้ค้างไว้..."
    git stash pop >/dev/null || echo "⚠️ คำเตือน: มีโค้ดบางส่วนชนกันตอนคืนค่า (Conflict) อาจต้องเข้าไปเช็คโค้ดดูอีกทีครับ"
fi

# 2. ติดตั้ง Dependencies
echo "📦 [2/4] กำลังติดตั้ง Dependencies ตัวหลัก (npm install)..."
npm install

echo "📦 กำลังติดตั้ง Dependencies สำหรับส่วน Desktop (cd electron && npm install)..."
cd electron
npm install
cd ..

# 3. Build เป็นไฟล์ .deb
echo "🔨 [3/4] กำลัง Build โค้ดเป็นแอป Linux (ขั้นตอนนี้อาจใช้เวลาหลายนาที)..."
# บังคับลดขนาด Memory และปิดโหมดบางอย่างเพื่อแก้บั๊กหลุดกลางคัน
export NODE_OPTIONS="--max-old-space-size=4096"
export NEXT_PRIVATE_BUILD_WORKER=1
rm -rf electron/dist-electron || true
npm run electron:build:linux

# 4. ค้นหาไฟล์ .deb ล่าสุดและติดตั้งทับ
echo "🔍 [4/4] กำลังค้นหาไฟล์ .deb และทำการติดตั้ง..."
# หาไฟล์ .deb ที่ตรงกับสถาปัตยกรรมเครื่อง (เช่น amd64)
SYS_ARCH=$(dpkg --print-architecture)
DEB_FILE=$(ls -t electron/dist-electron/*_${SYS_ARCH}.deb 2>/dev/null | head -n 1)

if [ -z "$DEB_FILE" ]; then
    echo "❌ Error: ไม่พบไฟล์ .deb สำหรับสถาปัตยกรรม $SYS_ARCH หลังจาก Build เสร็จ"
    exit 1
fi

echo "📦 พบไฟล์: $DEB_FILE"
echo "🔑 กำลังติดตั้งทับตัวเก่า (ระบบอาจถามรหัสผ่าน sudo ของคุณ)..."
sudo dpkg -i "$DEB_FILE"

echo "✅ เสร็จสมบูรณ์! ระบบได้ทำการอัปเดตและติดตั้ง OmniRoute ทับตัวเก่าเรียบร้อยแล้วครับ"
