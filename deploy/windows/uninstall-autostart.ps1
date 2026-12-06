# Menghapus tugas mulai-otomatis NOTAM.
Unregister-ScheduledTask -TaskName 'NOTAM - Nyalakan layanan' -Confirm:$false -ErrorAction SilentlyContinue
Unregister-ScheduledTask -TaskName 'NOTAM - Pemantau tunnel' -Confirm:$false -ErrorAction SilentlyContinue
'Tugas mulai-otomatis dan pemantau tunnel NOTAM dihapus (bila ada).'
