bits 32

; ==============================================================================
; KernelSweep System Service v1.7.5 (32-bit Native Windows Service in NASM)
; Detecção dinâmica de SystemDrive (funciona em C:, D:, E:, etc.)
; ==============================================================================
extern StartServiceCtrlDispatcherW
extern RegisterServiceCtrlHandlerW
extern SetServiceStatus
extern CreateEventW
extern SetEvent
extern WaitForSingleObject
extern CloseHandle
extern GetProcessHeap
extern HeapAlloc
extern HeapFree
extern FindFirstFileW
extern FindNextFileW
extern FindClose
extern DeleteFileW
extern RemoveDirectoryW
extern RegOpenKeyExW
extern RegCloseKey
extern GetEnvironmentVariableW
extern ExitProcess

%define SERVICE_WIN32_OWN_PROCESS       0x00000010
%define SERVICE_STOPPED                 0x00000001
%define SERVICE_START_PENDING           0x00000002
%define SERVICE_STOP_PENDING            0x00000003
%define SERVICE_RUNNING                 0x00000004

%define SERVICE_ACCEPT_STOP             0x00000001
%define SERVICE_ACCEPT_SHUTDOWN         0x00000004

%define SERVICE_CONTROL_STOP            0x00000001
%define SERVICE_CONTROL_SHUTDOWN        0x00000005

%define FILE_ATTRIBUTE_DIRECTORY        0x00000010
%define FILE_ATTRIBUTE_REPARSE_POINT    0x00000400
%define INVALID_HANDLE_VALUE            -1

%define HKEY_LOCAL_MACHINE              0x80000002
%define KEY_READ                        0x00020019

%define MAX_RECURSION_DEPTH             8
%define INTERVAL_15_MIN_MS              900000

section .rdata
    align 2
    svc_name_w      dw 'K','e','r','n','e','l','S','w','e','e','p', 0
    align 2
    env_sysdrive    dw 'S','y','s','t','e','m','D','r','i','v','e', 0
    align 2
    sfx_user_temp   dw '\','A','p','p','D','a','t','a','\','L','o','c','a','l','\','T','e','m','p', 0
    align 2
    sfx_explorer    dw '\','A','p','p','D','a','t','a','\','L','o','c','a','l','\','M','i','c','r','o','s','o','f','t','\','W','i','n','d','o','w','s','\','E','x','p','l','o','r','e','r', 0
    align 2
    pfx_thumbcache  dw 't','h','u','m','b','c','a','c','h','e', 0
    align 2
    pfx_iconcache   dw 'i','c','o','n','c','a','c','h','e','_', 0
    align 2
    reg_wu_reboot   dw 'S','O','F','T','W','A','R','E','\','M','i','c','r','o','s','o','f','t','\','W','i','n','d','o','w','s','\','C','u','r','r','e','n','t','V','e','r','s','i','o','n','\','W','i','n','d','o','w','s','U','p','d','a','t','e','\','A','u','t','o',' ','U','p','d','a','t','e','\','R','e','b','o','o','t','R','e','q','u','i','r','e','d', 0

section .data
    align 4
    g_hStatus       dd 0
    g_hStopEvent    dd 0
    g_hHeap         dd 0
    g_ListHead      dd 0

    align 2
    dir_win_temp    dw 'C',':','\','W','i','n','d','o','w','s','\','T','e','m','p', 0
    align 2
    dir_prefetch    dw 'C',':','\','W','i','n','d','o','w','s','\','P','r','e','f','e','t','c','h', 0
    align 2
    dir_wu_dl       dw 'C',':','\','W','i','n','d','o','w','s','\','S','o','f','t','w','a','r','e','D','i','s','t','r','i','b','u','t','i','o','n','\','D','o','w','n','l','o','a','d', 0
    align 2
    dir_users       dw 'C',':','\','U','s','e','r','s', 0

    align 4
    g_SvcStatus:
        dd SERVICE_WIN32_OWN_PROCESS
        dd SERVICE_START_PENDING
        dd 0
        dd 0
        dd 0
        dd 0
        dd 0

    align 4
    g_ServiceTable:
        dd svc_name_w
        dd _ServiceMain@8
        dd 0
        dd 0

section .text
    global _main

InitDynamicPaths:
    push ebp
    mov ebp, esp
    sub esp, 32
    push 16
    lea eax, [ebp - 32]
    push eax
    push env_sysdrive
    call GetEnvironmentVariableW
    cmp eax, 2
    jb .done
    mov ax, [ebp - 32]
    test ax, ax
    jz .done
    mov [dir_win_temp], ax
    mov [dir_prefetch], ax
    mov [dir_wu_dl], ax
    mov [dir_users], ax
.done:
    mov esp, ebp
    pop ebp
    ret

_main:
    call InitDynamicPaths
    call GetProcessHeap
    mov [g_hHeap], eax
    push g_ServiceTable
    call StartServiceCtrlDispatcherW
    push 0
    call ExitProcess

_ServiceCtrlHandler@4:
    push ebp
    mov ebp, esp
    mov eax, [ebp + 8]
    cmp eax, SERVICE_CONTROL_STOP
    je .do_stop
    cmp eax, SERVICE_CONTROL_SHUTDOWN
    je .do_stop
    jmp .done
.do_stop:
    mov dword [g_SvcStatus + 4], SERVICE_STOP_PENDING
    mov dword [g_SvcStatus + 8], 0
    push g_SvcStatus
    push dword [g_hStatus]
    call SetServiceStatus
    push dword [g_hStopEvent]
    call SetEvent
.done:
    mov esp, ebp
    pop ebp
    ret 4

_ServiceMain@8:
    push ebp
    mov ebp, esp
    push _ServiceCtrlHandler@4
    push svc_name_w
    call RegisterServiceCtrlHandlerW
    mov [g_hStatus], eax
    test eax, eax
    jz .exit_main
    push 0
    push 0
    push 1
    push 0
    call CreateEventW
    mov [g_hStopEvent], eax
    mov dword [g_SvcStatus + 4], SERVICE_RUNNING
    mov dword [g_SvcStatus + 8], SERVICE_ACCEPT_STOP | SERVICE_ACCEPT_SHUTDOWN
    push g_SvcStatus
    push dword [g_hStatus]
    call SetServiceStatus
.worker_loop:
    call RunCleanupCycle
    push INTERVAL_15_MIN_MS
    push dword [g_hStopEvent]
    call WaitForSingleObject
    test eax, eax
    jz .stop_service
    jmp .worker_loop
.stop_service:
    push dword [g_hStopEvent]
    call CloseHandle
    mov dword [g_SvcStatus + 4], SERVICE_STOPPED
    mov dword [g_SvcStatus + 8], 0
    push g_SvcStatus
    push dword [g_hStatus]
    call SetServiceStatus
.exit_main:
    mov esp, ebp
    pop ebp
    ret 8

IsWindowsUpdateRebootPending:
    push ebp
    mov ebp, esp
    sub esp, 4
    mov dword [ebp - 4], 0
    lea eax, [ebp - 4]
    push eax
    push KEY_READ
    push 0
    push reg_wu_reboot
    push HKEY_LOCAL_MACHINE
    call RegOpenKeyExW
    test eax, eax
    jnz .not_pending
    push dword [ebp - 4]
    call RegCloseKey
    mov eax, 1
    mov esp, ebp
    pop ebp
    ret
.not_pending:
    xor eax, eax
    mov esp, ebp
    pop ebp
    ret

RunCleanupCycle:
    push ebp
    mov ebp, esp
    push ebx
    push esi
    mov dword [g_ListHead], 0
    push 0
    push dir_win_temp
    call ScanFolderRecursive
    push 0
    push dir_prefetch
    call ScanFolderRecursive
    call ScanAllUsersData
    call IsWindowsUpdateRebootPending
    test eax, eax
    jnz .start_delete
    push 0
    push dir_wu_dl
    call ScanFolderRecursive
.start_delete:
    mov esi, [g_ListHead]
.delete_loop:
    test esi, esi
    jz .done
    mov ebx, [esi + 00h]
    mov eax, [esi + 04h]
    test eax, eax
    jnz .del_folder
    lea eax, [esi + 08h]
    push eax
    call DeleteFileW
    jmp .free_node
.del_folder:
    lea eax, [esi + 08h]
    push eax
    call RemoveDirectoryW
.free_node:
    push esi
    push 0
    push dword [g_hHeap]
    call HeapFree
    mov esi, ebx
    jmp .delete_loop
.done:
    mov dword [g_ListHead], 0
    pop esi
    pop ebx
    mov esp, ebp
    pop ebp
    ret

WStrLen:
    push ebp
    mov ebp, esp
    mov ecx, [ebp + 8]
    xor eax, eax
.loop:
    cmp word [ecx + eax*2], 0
    je .done
    inc eax
    jmp .loop
.done:
    mov esp, ebp
    pop ebp
    ret 4

ScanFolderRecursive:
    push ebp
    mov ebp, esp
    push ebx
    push esi
    push edi
    sub esp, 600
    mov eax, [ebp + 12]
    cmp eax, MAX_RECURSION_DEPTH
    jae .exit
    push dword [ebp + 8]
    call WStrLen
    mov [ebp - 600], eax
    lea eax, [eax*2 + 8]
    push eax
    push 0
    push dword [g_hHeap]
    call HeapAlloc
    test eax, eax
    jz .exit
    mov ebx, eax
    mov edi, ebx
    mov esi, [ebp + 8]
    mov ecx, [ebp - 600]
    rep movsw
    mov word [edi], '\'
    mov word [edi + 2], '*'
    mov word [edi + 4], 0
    lea eax, [ebp - 592]
    push eax
    push ebx
    call FindFirstFileW
    mov [ebp - 596], eax
    push ebx
    push 0
    push dword [g_hHeap]
    call HeapFree
    cmp dword [ebp - 596], INVALID_HANDLE_VALUE
    je .exit
.find_loop:
    mov eax, [ebp - 592]
    test eax, FILE_ATTRIBUTE_REPARSE_POINT
    jnz .next_file
    lea esi, [ebp - 592 + 2Ch]
    cmp word [esi], '.'
    jne .add_item
    cmp word [esi + 2], 0
    je .next_file
    cmp word [esi + 2], '.'
    jne .add_item
    cmp word [esi + 4], 0
    je .next_file
.add_item:
    push esi
    call WStrLen
    add eax, [ebp - 600]
    add eax, 2
    shl eax, 1
    add eax, 8
    push eax
    push 0
    push dword [g_hHeap]
    call HeapAlloc
    test eax, eax
    jz .next_file
    mov edi, eax
    mov eax, [ebp - 592]
    and eax, FILE_ATTRIBUTE_DIRECTORY
    shr eax, 4
    mov [edi + 04h], eax
    push edi
    lea edi, [edi + 08h]
    mov esi, [ebp + 8]
    mov ecx, [ebp - 600]
    rep movsw
    mov word [edi], '\'
    add edi, 2
    lea esi, [ebp - 592 + 2Ch]
    push esi
    call WStrLen
    mov ecx, eax
    rep movsw
    mov word [edi], 0
    pop edi
    mov eax, [g_ListHead]
    mov [edi + 00h], eax
    mov [g_ListHead], edi
    cmp dword [edi + 04h], 1
    jne .next_file
    mov eax, [ebp + 12]
    inc eax
    push eax
    lea eax, [edi + 08h]
    push eax
    call ScanFolderRecursive
.next_file:
    lea eax, [ebp - 592]
    push eax
    push dword [ebp - 596]
    call FindNextFileW
    test eax, eax
    jnz .find_loop
    push dword [ebp - 596]
    call FindClose
.exit:
    add esp, 600
    pop edi
    pop esi
    pop ebx
    mov esp, ebp
    pop ebp
    ret 8

MatchPrefix10W_CI:
    push ebp
    mov ebp, esp
    push esi
    push edi
    mov esi, [ebp + 8]
    mov edi, [ebp + 12]
    xor ecx, ecx
.loop:
    movzx eax, word [esi + ecx*2]
    test ax, ax
    jz .no
    cmp ax, 'A'
    jb .cmp
    cmp ax, 'Z'
    ja .cmp
    add ax, 20h
.cmp:
    cmp ax, [edi + ecx*2]
    jne .no
    inc ecx
    cmp ecx, 10
    jb .loop
    mov eax, 1
    jmp .done
.no:
    xor eax, eax
.done:
    pop edi
    pop esi
    mov esp, ebp
    pop ebp
    ret 8

ScanExplorerCache:
    push ebp
    mov ebp, esp
    push ebx
    push esi
    push edi
    sub esp, 600
    push dword [ebp + 8]
    call WStrLen
    mov [ebp - 600], eax
    lea eax, [eax*2 + 8]
    push eax
    push 0
    push dword [g_hHeap]
    call HeapAlloc
    test eax, eax
    jz .exit
    mov ebx, eax
    mov edi, ebx
    mov esi, [ebp + 8]
    mov ecx, [ebp - 600]
    rep movsw
    mov word [edi], '\'
    mov word [edi + 2], '*'
    mov word [edi + 4], 0
    lea eax, [ebp - 592]
    push eax
    push ebx
    call FindFirstFileW
    mov [ebp - 596], eax
    push ebx
    push 0
    push dword [g_hHeap]
    call HeapFree
    cmp dword [ebp - 596], INVALID_HANDLE_VALUE
    je .exit
.find_loop:
    mov eax, [ebp - 592]
    test eax, FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT
    jnz .next_file
    push pfx_thumbcache
    lea eax, [ebp - 592 + 2Ch]
    push eax
    call MatchPrefix10W_CI
    test eax, eax
    jnz .matched
    push pfx_iconcache
    lea eax, [ebp - 592 + 2Ch]
    push eax
    call MatchPrefix10W_CI
    test eax, eax
    jz .next_file
.matched:
    lea eax, [ebp - 592 + 2Ch]
    push eax
    call WStrLen
    add eax, [ebp - 600]
    add eax, 2
    shl eax, 1
    add eax, 8
    push eax
    push 0
    push dword [g_hHeap]
    call HeapAlloc
    test eax, eax
    jz .next_file
    mov edi, eax
    mov dword [edi + 04h], 0
    push edi
    lea edi, [edi + 08h]
    mov esi, [ebp + 8]
    mov ecx, [ebp - 600]
    rep movsw
    mov word [edi], '\'
    add edi, 2
    lea esi, [ebp - 592 + 2Ch]
    push esi
    call WStrLen
    mov ecx, eax
    rep movsw
    mov word [edi], 0
    pop edi
    mov eax, [g_ListHead]
    mov [edi + 00h], eax
    mov [g_ListHead], edi
.next_file:
    lea eax, [ebp - 592]
    push eax
    push dword [ebp - 596]
    call FindNextFileW
    test eax, eax
    jnz .find_loop
    push dword [ebp - 596]
    call FindClose
.exit:
    add esp, 600
    pop edi
    pop esi
    pop ebx
    mov esp, ebp
    pop ebp
    ret 4

ScanAllUsersData:
    push ebp
    mov ebp, esp
    push ebx
    push esi
    push edi
    sub esp, 600
    push 32
    push 0
    push dword [g_hHeap]
    call HeapAlloc
    test eax, eax
    jz .exit
    mov ebx, eax
    mov edi, ebx
    mov esi, dir_users
    mov ecx, 8
    rep movsw
    mov word [edi], '\'
    mov word [edi + 2], '*'
    mov word [edi + 4], 0
    lea eax, [ebp - 592]
    push eax
    push ebx
    call FindFirstFileW
    mov [ebp - 596], eax
    push ebx
    push 0
    push dword [g_hHeap]
    call HeapFree
    cmp dword [ebp - 596], INVALID_HANDLE_VALUE
    je .exit
.user_loop:
    mov eax, [ebp - 592]
    test eax, FILE_ATTRIBUTE_DIRECTORY
    jz .next_user
    test eax, FILE_ATTRIBUTE_REPARSE_POINT
    jnz .next_user
    lea esi, [ebp - 592 + 2Ch]
    cmp word [esi], '.'
    jne .check_public
    cmp word [esi + 2], 0
    je .next_user
    cmp word [esi + 2], '.'
    jne .check_public
    cmp word [esi + 4], 0
    je .next_user
.check_public:
    cmp dword [esi], 0x00750050
    jne .scan_user
    cmp dword [esi + 4], 0x006C0062
    jne .scan_user
    cmp dword [esi + 8], 0x00630069
    jne .scan_user
    cmp word [esi + 12], 0
    je .next_user
.scan_user:
    push esi
    call WStrLen
    mov [ebp - 600], eax
    add eax, 30
    shl eax, 1
    push eax
    push 0
    push dword [g_hHeap]
    call HeapAlloc
    test eax, eax
    jz .next_user
    mov ebx, eax
    mov edi, ebx
    mov esi, dir_users
    mov ecx, 8
    rep movsw
    mov word [edi], '\'
    add edi, 2
    lea esi, [ebp - 592 + 2Ch]
    mov ecx, [ebp - 600]
    rep movsw
    mov esi, sfx_user_temp
    mov ecx, 19
    rep movsw
    mov word [edi], 0
    push 0
    push ebx
    call ScanFolderRecursive
    push ebx
    push 0
    push dword [g_hHeap]
    call HeapFree
    mov eax, [ebp - 600]
    add eax, 52
    shl eax, 1
    push eax
    push 0
    push dword [g_hHeap]
    call HeapAlloc
    test eax, eax
    jz .next_user
    mov ebx, eax
    mov edi, ebx
    mov esi, dir_users
    mov ecx, 8
    rep movsw
    mov word [edi], '\'
    add edi, 2
    lea esi, [ebp - 592 + 2Ch]
    mov ecx, [ebp - 600]
    rep movsw
    mov esi, sfx_explorer
    mov ecx, 41
    rep movsw
    mov word [edi], 0
    push ebx
    call ScanExplorerCache
    push ebx
    push 0
    push dword [g_hHeap]
    call HeapFree
.next_user:
    lea eax, [ebp - 592]
    push eax
    push dword [ebp - 596]
    call FindNextFileW
    test eax, eax
    jnz .user_loop
    push dword [ebp - 596]
    call FindClose
.exit:
    add esp, 600
    pop edi
    pop esi
    pop ebx
    mov esp, ebp
    pop ebp
    ret
