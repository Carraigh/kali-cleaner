#!/bin/bash
# kali-cleaner.sh — Графическая утилита для очистки и оптимизации Kali Linux
# Версия: 2.0 GUI | Лицензия: MIT | Автор: Carraigh & AI Assistant

# === ПЕРЕМЕННЫЕ ===
LOG_FILE="/tmp/kali_cleaner_log.txt"
USER_HOME=$(eval echo ~$USER)
ZERO_FILE="$USER_HOME/zero.fill"

# === ФУНКЦИЯ БЕЗОПАСНОЙ ОТMEНЫ ===
cancel_cleanup() {
    kill $(jobs -p) 2>/dev/null
    pkill -P $$ dd 2>/dev/null

    if [ -f "$ZERO_FILE" ]; then
        zenity --error --text="❌ Процесс отменён.\nУдаляю временный файл затирания..." --title="Отмена"
        rm -f "$ZERO_FILE"
    else
        zenity --info --text="✅ Процесс отменён." --title="Отмена"
    fi
    exit 0
}

trap cancel_cleanup INT TERM

rm -f "$LOG_FILE" "$ZERO_FILE"
touch "$LOG_FILE"

if ! command -v zenity &> /dev/null; then
    notify-send "Ошибка" "Не установлен пакет zenity.\nУстановите: sudo apt install zenity"
    exit 1
fi

# === ВЫБОР РЕЖИМА ===
MODE=$(zenity --list --radiolist \
    --title="🧹 Kali Cleaner — Выбор режима очистки" \
    --text="Выберите режим работы (кликните на строку для выбора):" \
    --column="" \
    --column="Режим" \
    --column="" \
    --width=800 \
    --hide-header \
    TRUE "  1. Быстрая очистка  " "       Кэш apt, логи, корзина, автоудаление (~2 мин)" \
    FALSE "  2. Оптимизация SSD  " "       Быстрая + TRIM для SSD дисков (~5 мин)" \
    FALSE "  3. Затирание HDD  " "       Быстрая + безопасное стирание нулями (~1-2 часа)" \
    --ok-label="🚀 Запустить очистку" \
    --cancel-label=" Отмена")

if [ $? -ne 0 ]; then
    exit 0
fi

MODE_NUM=$(echo "$MODE" | grep -o '[0-9]')

# === ПРОГРЕСС-БАР И ВЫПОЛНЕНИЕ ===
{
    echo 5;  echo "# Подготовка..."
    rm -f "$LOG_FILE" "$ZERO_FILE"
    touch "$LOG_FILE"

    echo 10; echo "# 📦 Очистка кэша apt и dpkg..."
    sudo apt clean >/dev/null 2>&1
    sudo rm -rf /var/cache/apt/pkgcache.bin /var/cache/apt/srcpkgcache.bin 2>/dev/null

    echo 20; echo "# 🗑️ Удаление осиротевших пакетов (autoremove)..."
    sudo apt autoremove --purge -y >/dev/null 2>&1

    echo 30; echo "# 📜 Очистка системных журналов (systemd)..."
    sudo journalctl --vacuum-time=7d >/dev/null 2>&1

    echo 40; echo "# 🗂️ Очистка пользовательского кэша и корзины..."
    rm -rf ~/.cache/thumbnails/* ~/.local/share/Trash/files/* ~/.local/share/Trash/info/* 2>/dev/null

    # --- SSD РЕЖИМ ---
    if [ "$MODE_NUM" = "2" ]; then
        echo 60; echo "# 💾 Оптимизация SSD (TRIM)..."
        sudo fstrim -av >/dev/null 2>&1
        echo 80; echo "# ✅ TRIM завершён."
    fi

    # --- HDD РЕЖИМ ---
    if [ "$MODE_NUM" = "3" ]; then
        echo 55; echo "# 🔥 Затирание свободного места (HDD)..."
        echo 60; echo "# ⏳ Запись нулей на диск (может занять 1-2 часа)..."
        dd if=/dev/zero of="$ZERO_FILE" bs=64M status=progress 2>/dev/null

        if [ -f "$ZERO_FILE" ]; then
            echo 80; echo "# 💾 Синхронизация дисков (sync)..."
            sync
            echo 90; echo "# 🗑️ Удаление временного файла..."
            rm -f "$ZERO_FILE"
        fi
    fi

    echo 100; echo "# ✅ Готово!"
} | zenity --progress \
    --title="Kali Cleaner" \
    --text="Инициализация..." \
    --percentage=0 \
    --auto-close \
    --auto-kill

# === ФИНАЛЬНОЕ ОКНО ===
if [ $? -eq 0 ]; then
    zenity --info --title="✅ Успех!" \
           --text="Система успешно очищена и оптимизирована.\n\n📄 Лог операции: $LOG_FILE\n(Автоматически удалится при следующем запуске)" \
           --width=450 --height=200
fi

trap - INT TERM
exit 0
