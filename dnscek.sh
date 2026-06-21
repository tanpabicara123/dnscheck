#!/bin/bash

# ==========================================
# KONFIGURASI WARNA & VARIABEL
# ==========================================
GREEN='\e[32m'
RED='\e[31m'
YELLOW='\e[33m'
CYAN='\e[36m'
NC='\e[0m'

TARGET_FILE="iplist.txt"

if [ ! -f "$TARGET_FILE" ]; then
    echo -e "8.8.8.8\n8.8.4.4\n1.1.1.1\n1.0.0.1\n9.9.9.9\n208.67.222.222" > "$TARGET_FILE"
fi

# ==========================================
# FUNGSI: GRAFIK BATANG ASCII
# ==========================================
get_bar() {
    local score=$1
    local blocks=$(awk -v s="$score" 'BEGIN {
        if(s < 30) print 10;
        else if(s < 50) print 8;
        else if(s < 80) print 6;
        else if(s < 120) print 4;
        else if(s < 200) print 2;
        else print 1;
    }')
    
    local filled=""
    local empty=""
    for ((i=0; i<blocks; i++)); do filled="${filled}█"; done
    for ((i=0; i<10-blocks; i++)); do empty="${empty}░"; done
    echo "[${filled}${empty}]"
}

# ==========================================
# FUNGSI: MESIN PING PARALEL
# ==========================================
run_ping() {
    total_up=0
    total_down=0
    current_ip=0
    results_list=""
    
    clear
    if [ ! -f "$TARGET_FILE" ] || [ ! -s "$TARGET_FILE" ]; then
        echo -e "${RED}File $TARGET_FILE kosong atau tidak ditemukan!${NC}"
        echo -e "Silakan isi IP terlebih dahulu menggunakan Menu 3."
        echo "Tekan Enter untuk kembali..."
        read
        return
    fi

    total_ips=$(tr -d '\r' < "$TARGET_FILE" | sed '/^[[:space:]]*$/d' | wc -l)

    echo -e "${CYAN}--- Pengaturan Ping ---${NC}"
    read -p "Jumlah paket ping per IP (Enter untuk 3): " PING_COUNT
    if ! [[ "$PING_COUNT" =~ ^[0-9]+$ ]]; then PING_COUNT=3; fi

    LOG_FILE="hasil_dns_$(date +%Y%m%d_%H%M%S).log"
    echo "Laporan DNS Paralel - Target: $TARGET_FILE - $(date)" > "$LOG_FILE"
    echo "===================================================" >> "$LOG_FILE"

    echo -e "\n${YELLOW}Menembakkan ping ke $total_ips IP secara bersamaan...${NC}"
    echo -e "${YELLOW}===================================================${NC}"

    TEMP_FILE=$(mktemp)

    while IFS= read -r ip; do
        ip=$(echo "$ip" | tr -d '\r')
        [ -z "$ip" ] && continue
        
        (
            ping_output=$(ping -c "$PING_COUNT" -W 1 "$ip" 2>&1)
            if [ $? -eq 0 ]; then
                rtt_stats=$(echo "$ping_output" | tail -n 1 | awk '{print $4}')
                latency=$(echo "$rtt_stats" | cut -d '/' -f 2)
                jitter=$(echo "$rtt_stats" | cut -d '/' -f 4)
                [ -z "$jitter" ] && jitter="0.000"
                
                skor=$(awk -v l="$latency" -v j="$jitter" 'BEGIN {print l + (j * 1.5)}')
                echo "UP|$ip|$latency|$jitter|$skor" >> "$TEMP_FILE"
            else
                echo "DOWN|$ip|0|0|9999" >> "$TEMP_FILE"
            fi
        ) &
    done < "$TARGET_FILE"

    wait

    while IFS='|' read -r status ip latency jitter skor; do
        ((current_ip++))
        progress_text="[ ${current_ip} / ${total_ips} ]"
        
        if [ "$status" == "UP" ]; then
            bar=$(get_bar "$skor")
            echo -e "${CYAN}${progress_text}${NC} ${GREEN}[ UP ] $ip : ${latency} ms | Jitter: ${jitter} ms ${YELLOW}${bar}${NC}"
            
            results_list="${results_list}${skor} ${latency} ${jitter} ${ip}\n"
            echo "${progress_text} [ UP ] $ip : ${latency} ms | Jitter: ${jitter} ms | Skor: ${skor}" >> "$LOG_FILE"
            ((total_up++))
        else
            echo -e "${CYAN}${progress_text}${NC} ${RED}[DOWN] $ip${NC}"
            echo "${progress_text} [DOWN] $ip" >> "$LOG_FILE"
            ((total_down++))
        fi
    done < "$TEMP_FILE"

    rm "$TEMP_FILE"

    echo -e "${YELLOW}===================================================${NC}"
    echo -e "${GREEN}Total UP   : $total_up${NC} | ${RED}Total DOWN : $total_down${NC}"

    if [ -n "$results_list" ]; then
        echo -e "\n${YELLOW}🏆 Top 3 DNS Terbaik (Berdasarkan Kestabilan):${NC}"
        top_3=$(echo -e "$results_list" | sed '/^[[:space:]]*$/d' | sort -n | head -n 3 | awk '{print "- " $4 " (Latensi: " $2 " ms | Jitter: " $3 " ms)"}')
        echo -e "${GREEN}${top_3}${NC}"
        
        echo "===================================================" >> "$LOG_FILE"
        echo "Total UP: $total_up | Total DOWN: $total_down" >> "$LOG_FILE"
        echo -e "Top 3 DNS Terbaik:\n$(echo -e "$results_list" | sed '/^[[:space:]]*$/d' | sort -n | head -n 3 | awk '{print "- " $4 " (Latensi: " $2 " ms | Jitter: " $3 " ms)"}')" >> "$LOG_FILE"
    fi
    
    echo -e "\n${CYAN}Laporan tersimpan di: $LOG_FILE${NC}"
    echo "Tekan Enter untuk kembali ke menu utama..."
    read
}

# ==========================================
# FUNGSI: MANAJEMEN LOG
# ==========================================
manage_logs() {
    while true; do
        clear
        echo -e "${CYAN}===========================================${NC}"
        echo -e "${GREEN}            MANAJEMEN LOG PING             ${NC}"
        echo -e "${CYAN}===========================================${NC}"
        
        log_count=$(ls -1 hasil_dns_*.log 2>/dev/null | wc -l)
        
        if [ "$log_count" -eq 0 ]; then
            echo -e "${YELLOW}Tidak ada file log yang tersimpan saat ini.${NC}"
            echo -e "${CYAN}===========================================${NC}"
            echo "Tekan Enter untuk kembali..."
            read
            return
        fi

        echo -e "Total Log Tersimpan : ${YELLOW}$log_count file${NC}\n"
        echo -e "  [ 1 ] Lihat Laporan Log Terakhir"
        echo -e "  [ 2 ] Lihat Log Tertentu (Pilih File)"
        echo -e "  [ 3 ] Hapus Log Tertentu (Pilih File)"
        echo -e "  [ 4 ] Hapus Semua Log Sekaligus"
        echo -e "  [ 5 ] Kembali ke Menu Utama"
        echo -e ""
        echo -e "${CYAN}===========================================${NC}"
        read -p "Pilih menu (1-5): " LOG_MENU

        case $LOG_MENU in
            1)
                latest_log=$(ls -t hasil_dns_*.log | head -n 1)
                clear
                echo -e "${YELLOW}Menampilkan log: $latest_log${NC}"
                echo -e "${CYAN}===================================================${NC}"
                cat "$latest_log"
                echo -e "${CYAN}===================================================${NC}"
                echo -e "\nTekan Enter untuk kembali..."
                read
                ;;
            2)
                view_specific_log
                ;;
            3)
                delete_specific_log
                ;;
            4)
                echo -e "\n${RED}PERINGATAN!${NC}"
                read -p "Anda yakin ingin menghapus semua ($log_count) file log? (y/n): " CONFIRM
                if [[ "$CONFIRM" =~ ^[Yy]$ ]]; then
                    rm hasil_dns_*.log
                    echo -e "${GREEN}Semua file log berhasil dihapus!${NC}"
                    sleep 1
                fi
                ;;
            5)
                return
                ;;
            *)
                echo -e "${RED}Pilihan tidak valid!${NC}"
                sleep 1
                ;;
        esac
    done
}

view_specific_log() {
    while true; do
        clear
        echo -e "${CYAN}--- Lihat Log Tertentu ---${NC}"
        
        logs=(hasil_dns_*.log)
        
        if [ ${#logs[@]} -eq 0 ] || [ ! -f "${logs[0]}" ]; then
            echo -e "${YELLOW}Tidak ada log yang tersimpan.${NC}"
            sleep 1
            return
        fi

        for i in "${!logs[@]}"; do
            echo "  [ $((i+1)) ] ${logs[$i]}"
        done
        echo "  [ 0 ] Batal / Kembali"
        echo -e "${CYAN}--------------------------${NC}"
        read -p "Pilih nomor log yang ingin dilihat (0 untuk batal): " VIEW_CHOICE

        if [[ "$VIEW_CHOICE" == "0" ]]; then
            return
        elif [[ "$VIEW_CHOICE" =~ ^[0-9]+$ ]] && [ "$VIEW_CHOICE" -gt 0 ] && [ "$VIEW_CHOICE" -le "${#logs[@]}" ]; then
            target_file="${logs[$((VIEW_CHOICE-1))]}"
            clear
            echo -e "${YELLOW}Menampilkan log: $target_file${NC}"
            echo -e "${CYAN}===================================================${NC}"
            cat "$target_file"
            echo -e "${CYAN}===================================================${NC}"
            echo -e "\nTekan Enter untuk kembali..."
            read
        else
            echo -e "${RED}Pilihan tidak valid!${NC}"
            sleep 1
        fi
    done
}

delete_specific_log() {
    while true; do
        clear
        echo -e "${CYAN}--- Hapus Log Tertentu ---${NC}"
        
        logs=(hasil_dns_*.log)
        
        if [ ${#logs[@]} -eq 0 ] || [ ! -f "${logs[0]}" ]; then
            echo -e "${YELLOW}Semua log sudah habis terhapus.${NC}"
            sleep 1
            return
        fi

        for i in "${!logs[@]}"; do
            echo "  [ $((i+1)) ] ${logs[$i]}"
        done
        echo "  [ 0 ] Batal / Kembali"
        echo -e "${CYAN}--------------------------${NC}"
        read -p "Pilih nomor log yang akan dihapus (0 untuk batal): " DEL_CHOICE

        if [[ "$DEL_CHOICE" == "0" ]]; then
            return
        elif [[ "$DEL_CHOICE" =~ ^[0-9]+$ ]] && [ "$DEL_CHOICE" -gt 0 ] && [ "$DEL_CHOICE" -le "${#logs[@]}" ]; then
            target_file="${logs[$((DEL_CHOICE-1))]}"
            rm "$target_file"
            echo -e "${GREEN}File '$target_file' berhasil dihapus!${NC}"
            sleep 1
        else
            echo -e "${RED}Pilihan tidak valid!${NC}"
            sleep 1
        fi
    done
}

# ==========================================
# LOOP MENU UTAMA
# ==========================================
while true; do
    clear
    echo -e "${CYAN}===========================================${NC}"
    echo -e "${GREEN}         DNS PING CHECKER PRO v5.1         ${NC}"
    echo -e "${CYAN}===========================================${NC}"
    echo -e "Target File Saat Ini : ${YELLOW}$TARGET_FILE${NC}"
    echo -e ""
    echo -e "  [ 1 ] Mulai Pengecekan DNS"
    echo -e "  [ 2 ] Ganti File Target IP"
    echo -e "  [ 3 ] Edit File Target (via Nano)"
    echo -e "  [ 4 ] Manajemen Log (Lihat/Hapus)"
    echo -e "  [ 5 ] Keluar Aplikasi"
    echo -e ""
    echo -e "${CYAN}===========================================${NC}"
    read -p "Pilih menu (1-5): " PILIHAN

    case $PILIHAN in
        1) run_ping ;;
        2)
            echo -e "\n${CYAN}--- Ganti Target File ---${NC}"
            read -p "Masukkan nama file IP (contoh: ip_gaming.txt): " NEW_FILE
            if [ -n "$NEW_FILE" ]; then
                TARGET_FILE="$NEW_FILE"
                if [ ! -f "$TARGET_FILE" ]; then
                    echo -e "${YELLOW}File belum ada. Membuat file kosong: $TARGET_FILE${NC}"
                    touch "$TARGET_FILE"
                else
                    echo -e "${GREEN}Target berhasil diubah ke: $TARGET_FILE${NC}"
                fi
                sleep 1
            else
                echo -e "${RED}Nama file tidak boleh kosong!${NC}"
                sleep 1
            fi
            ;;
        3) nano "$TARGET_FILE" ;;
        4) manage_logs ;;
        5)
            echo -e "\n${GREEN}Terima kasih telah menggunakan aplikasi ini!${NC}"
            exit 0
            ;;
        *)
            echo -e "${RED}Pilihan tidak valid!${NC}"
            sleep 1
            ;;
    esac
done
