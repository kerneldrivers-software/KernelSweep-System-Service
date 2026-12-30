bits 64
default rel

; ==============================================================================
; KernelSweep System Service v1.7.5 (64-bit Native Windows Service in NASM)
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
    align 8
    g_hStatus       dq 0
    g_hStopEvent    dq 0
    g_hHeap         dq 0
    g_ListHead      dq 0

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

    align 8
    g_ServiceTable:
        dq svc_name_w
        dq ServiceMain
        dq 0
        dq 0

section .text
    global main

InitDynamicPaths:
    sub rsp, 48h
    lea rcx, [env_sysdrive]
    lea rdx, [rsp + 20h]
    mov r8d, 16
    call GetEnvironmentVariableW
    cmp eax, 2
    jb .done
    mov ax, [rsp + 20h]
    test ax, ax
    jz .done
    mov [dir_win_temp], ax
    mov [dir_prefetch], ax
    mov [dir_wu_dl], ax
    mov [dir_users], ax
.done:
    add rsp, 48h
    ret

main:
    sub rsp, 28h
    call InitDynamicPaths
    call GetProcessHeap
    mov [g_hHeap], rax
    lea rcx, [g_ServiceTable]
    call StartServiceCtrlDispatcherW
    xor ecx, ecx
    call ExitProcess

ServiceCtrlHandler:
    sub rsp, 28h
    cmp ecx, SERVICE_CONTROL_STOP
    je .do_stop
    cmp ecx, SERVICE_CONTROL_SHUTDOWN
    je .do_stop
    jmp .done
.do_stop:
    mov dword [g_SvcStatus + 4], SERVICE_STOP_PENDING
    mov dword [g_SvcStatus + 8], 0
    mov rcx, [g_hStatus]
    lea rdx, [g_SvcStatus]
    call SetServiceStatus
    mov rcx, [g_hStopEvent]
    call SetEvent
.done:
    add rsp, 28h
    ret

ServiceMain:
    sub rsp, 28h
    lea rcx, [svc_name_w]
    lea rdx, [ServiceCtrlHandler]
    call RegisterServiceCtrlHandlerW
    mov [g_hStatus], rax
    test rax, rax
    jz .exit_main
    xor ecx, ecx
    mov edx, 1
    xor r8d, r8d
    xor r9d, r9d
    call CreateEventW
    mov [g_hStopEvent], rax
    mov dword [g_SvcStatus + 4], SERVICE_RUNNING
    mov dword [g_SvcStatus + 8], SERVICE_ACCEPT_STOP | SERVICE_ACCEPT_SHUTDOWN
    mov rcx, [g_hStatus]
    lea rdx, [g_SvcStatus]
    call SetServiceStatus
.worker_loop:
    call RunCleanupCycle
    mov rcx, [g_hStopEvent]
    mov edx, INTERVAL_15_MIN_MS
    call WaitForSingleObject
    test eax, eax
    jz .stop_service
    jmp .worker_loop
.stop_service:
    mov rcx, [g_hStopEvent]
    call CloseHandle
    mov dword [g_SvcStatus + 4], SERVICE_STOPPED
    mov dword [g_SvcStatus + 8], 0
    mov rcx, [g_hStatus]
    lea rdx, [g_SvcStatus]
    call SetServiceStatus
.exit_main:
    add rsp, 28h
    ret

IsWindowsUpdateRebootPending:
    sub rsp, 38h
    mov qword [rsp + 28h], 0
    mov rcx, HKEY_LOCAL_MACHINE
    lea rdx, [reg_wu_reboot]
    xor r8d, r8d
    mov r9d, KEY_READ
    lea rax, [rsp + 28h]
    mov [rsp + 20h], rax
    call RegOpenKeyExW
    test eax, eax
    jnz .not_pending
    mov rcx, [rsp + 28h]
    call RegCloseKey
    mov eax, 1
    add rsp, 38h
    ret
.not_pending:
    xor eax, eax
    add rsp, 38h
    ret

RunCleanupCycle:
    push rbx
    push rsi
    sub rsp, 28h
    mov qword [g_ListHead], 0
    lea rcx, [dir_win_temp]
    xor edx, edx
    call ScanFolderRecursive
    lea rcx, [dir_prefetch]
    xor edx, edx
    call ScanFolderRecursive
    call ScanAllUsersData
    call IsWindowsUpdateRebootPending
    test eax, eax
    jnz .start_delete
    lea rcx, [dir_wu_dl]
    xor edx, edx
    call ScanFolderRecursive
.start_delete:
    mov rsi, [g_ListHead]
.delete_loop:
    test rsi, rsi
    jz .done
    mov rbx, [rsi + 00h]
    mov eax, [rsi + 08h]
    test eax, eax
    jnz .del_folder
    lea rcx, [rsi + 10h]
    call DeleteFileW
    jmp .free_node
.del_folder:
    lea rcx, [rsi + 10h]
    call RemoveDirectoryW
.free_node:
    mov rcx, [g_hHeap]
    xor edx, edx
    mov r8, rsi
    call HeapFree
    mov rsi, rbx
    jmp .delete_loop
.done:
    mov qword [g_ListHead], 0
    add rsp, 28h
    pop rsi
    pop rbx
    ret

WStrLen:
    xor eax, eax
.loop:
    cmp word [rcx + rax*2], 0
    je .done
    inc rax
    jmp .loop
.done:
    ret

ScanFolderRecursive:
    push rbx
    push rsi
    push rdi
    push r12
    push r13
    push r14
    sub rsp, 278h
    cmp edx, MAX_RECURSION_DEPTH
    jae .exit
    mov r12, rcx
    mov [rsp + 270h], edx
    mov rcx, r12
    call WStrLen
    mov r13, rax
    lea r8, [r13*2 + 8]
    mov rcx, [g_hHeap]
    xor edx, edx
    call HeapAlloc
    test rax, rax
    jz .exit
    mov r14, rax
    mov rdi, r14
    mov rsi, r12
    mov rcx, r13
    rep movsw
    mov word [rdi], '\'
    mov word [rdi + 2], '*'
    mov word [rdi + 4], 0
    mov rcx, r14
    lea rdx, [rsp + 20h]
    call FindFirstFileW
    mov rbx, rax
    mov rcx, [g_hHeap]
    xor edx, edx
    mov r8, r14
    call HeapFree
    cmp rbx, INVALID_HANDLE_VALUE
    je .exit
.find_loop:
    mov eax, [rsp + 20h]
    test eax, FILE_ATTRIBUTE_REPARSE_POINT
    jnz .next_file
    lea rsi, [rsp + 20h + 2Ch]
    cmp word [rsi], '.'
    jne .add_item
    cmp word [rsi + 2], 0
    je .next_file
    cmp word [rsi + 2], '.'
    jne .add_item
    cmp word [rsi + 4], 0
    je .next_file
.add_item:
    mov rcx, rsi
    call WStrLen
    lea r8, [r13 + rax + 2]
    shl r8, 1
    add r8, 16
    mov rcx, [g_hHeap]
    xor edx, edx
    call HeapAlloc
    test rax, rax
    jz .next_file
    mov rdi, rax
    mov eax, [rsp + 20h]
    and eax, FILE_ATTRIBUTE_DIRECTORY
    shr eax, 4
    mov [rdi + 08h], eax
    push rdi
    lea rdi, [rdi + 10h]
    mov rsi, r12
    mov rcx, r13
    rep movsw
    mov word [rdi], '\'
    add rdi, 2
    lea rsi, [rsp + 28h + 2Ch]
    mov rcx, rsi
    call WStrLen
    mov rcx, rax
    rep movsw
    mov word [rdi], 0
    pop rdi
    mov rax, [g_ListHead]
    mov [rdi + 00h], rax
    mov [g_ListHead], rdi
    cmp dword [rdi + 08h], 1
    jne .next_file
    lea rcx, [rdi + 10h]
    mov edx, [rsp + 270h]
    inc edx
    call ScanFolderRecursive
.next_file:
    mov rcx, rbx
    lea rdx, [rsp + 20h]
    call FindNextFileW
    test eax, eax
    jnz .find_loop
    mov rcx, rbx
    call FindClose
.exit:
    add rsp, 278h
    pop r14
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    ret

MatchPrefix10W_CI:
    xor r8d, r8d
.loop:
    movzx eax, word [rcx + r8*2]
    test ax, ax
    jz .no
    cmp ax, 'A'
    jb .cmp
    cmp ax, 'Z'
    ja .cmp
    add ax, 20h
.cmp:
    cmp ax, [rdx + r8*2]
    jne .no
    inc r8d
    cmp r8d, 10
    jb .loop
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret

ScanExplorerCache:
    push rbx
    push rsi
    push rdi
    push r12
    push r13
    push r14
    sub rsp, 278h
    mov r12, rcx
    call WStrLen
    mov r13, rax
    lea r8, [r13*2 + 8]
    mov rcx, [g_hHeap]
    xor edx, edx
    call HeapAlloc
    test rax, rax
    jz .exit
    mov r14, rax
    mov rdi, r14
    mov rsi, r12
    mov rcx, r13
    rep movsw
    mov word [rdi], '\'
    mov word [rdi + 2], '*'
    mov word [rdi + 4], 0
    mov rcx, r14
    lea rdx, [rsp + 20h]
    call FindFirstFileW
    mov rbx, rax
    mov rcx, [g_hHeap]
    xor edx, edx
    mov r8, r14
    call HeapFree
    cmp rbx, INVALID_HANDLE_VALUE
    je .exit
.find_loop:
    mov eax, [rsp + 20h]
    test eax, FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT
    jnz .next_file
    lea rcx, [rsp + 20h + 2Ch]
    lea rdx, [pfx_thumbcache]
    call MatchPrefix10W_CI
    test eax, eax
    jnz .matched
    lea rcx, [rsp + 20h + 2Ch]
    lea rdx, [pfx_iconcache]
    call MatchPrefix10W_CI
    test eax, eax
    jz .next_file
.matched:
    lea rcx, [rsp + 20h + 2Ch]
    call WStrLen
    lea r8, [r13 + rax + 2]
    shl r8, 1
    add r8, 16
    mov rcx, [g_hHeap]
    xor edx, edx
    call HeapAlloc
    test rax, rax
    jz .next_file
    mov rdi, rax
    mov dword [rdi + 08h], 0
    push rdi
    lea rdi, [rdi + 10h]
    mov rsi, r12
    mov rcx, r13
    rep movsw
    mov word [rdi], '\'
    add rdi, 2
    lea rsi, [rsp + 28h + 2Ch]
    mov rcx, rsi
    call WStrLen
    mov rcx, rax
    rep movsw
    mov word [rdi], 0
    pop rdi
    mov rax, [g_ListHead]
    mov [rdi + 00h], rax
    mov [g_ListHead], rdi
.next_file:
    mov rcx, rbx
    lea rdx, [rsp + 20h]
    call FindNextFileW
    test eax, eax
    jnz .find_loop
    mov rcx, rbx
    call FindClose
.exit:
    add rsp, 278h
    pop r14
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    ret

ScanAllUsersData:
    push rbx
    push rsi
    push rdi
    push r12
    push r13
    sub rsp, 280h
    mov rcx, [g_hHeap]
    xor edx, edx
    mov r8d, 32
    call HeapAlloc
    test rax, rax
    jz .exit
    mov r12, rax
    mov rdi, r12
    lea rsi, [dir_users]
    mov ecx, 8
    rep movsw
    mov word [rdi], '\'
    mov word [rdi + 2], '*'
    mov word [rdi + 4], 0
    mov rcx, r12
    lea rdx, [rsp + 20h]
    call FindFirstFileW
    mov rbx, rax
    mov rcx, [g_hHeap]
    xor edx, edx
    mov r8, r12
    call HeapFree
    cmp rbx, INVALID_HANDLE_VALUE
    je .exit
.user_loop:
    mov eax, [rsp + 20h]
    test eax, FILE_ATTRIBUTE_DIRECTORY
    jz .next_user
    test eax, FILE_ATTRIBUTE_REPARSE_POINT
    jnz .next_user
    lea rsi, [rsp + 20h + 2Ch]
    cmp word [rsi], '.'
    jne .check_public
    cmp word [rsi + 2], 0
    je .next_user
    cmp word [rsi + 2], '.'
    jne .check_public
    cmp word [rsi + 4], 0
    je .next_user
.check_public:
    cmp dword [rsi], 0x00750050
    jne .scan_user
    cmp dword [rsi + 4], 0x006C0062
    jne .scan_user
    cmp dword [rsi + 8], 0x00630069
    jne .scan_user
    cmp word [rsi + 12], 0
    je .next_user
.scan_user:
    mov rcx, rsi
    call WStrLen
    mov r13, rax
    lea r8, [r13 + 30]
    shl r8, 1
    mov rcx, [g_hHeap]
    xor edx, edx
    call HeapAlloc
    test rax, rax
    jz .next_user
    mov r12, rax
    mov rdi, r12
    lea rsi, [dir_users]
    mov ecx, 8
    rep movsw
    mov word [rdi], '\'
    add rdi, 2
    lea rsi, [rsp + 20h + 2Ch]
    mov rcx, r13
    rep movsw
    lea rsi, [sfx_user_temp]
    mov ecx, 19
    rep movsw
    mov word [rdi], 0
    mov rcx, r12
    xor edx, edx
    call ScanFolderRecursive
    mov rcx, [g_hHeap]
    xor edx, edx
    mov r8, r12
    call HeapFree
    lea r8, [r13 + 52]
    shl r8, 1
    mov rcx, [g_hHeap]
    xor edx, edx
    call HeapAlloc
    test rax, rax
    jz .next_user
    mov r12, rax
    mov rdi, r12
    lea rsi, [dir_users]
    mov ecx, 8
    rep movsw
    mov word [rdi], '\'
    add rdi, 2
    lea rsi, [rsp + 20h + 2Ch]
    mov rcx, r13
    rep movsw
    lea rsi, [sfx_explorer]
    mov ecx, 41
    rep movsw
    mov word [rdi], 0
    mov rcx, r12
    call ScanExplorerCache
    mov rcx, [g_hHeap]
    xor edx, edx
    mov r8, r12
    call HeapFree
.next_user:
    mov rcx, rbx
    lea rdx, [rsp + 20h]
    call FindNextFileW
    test eax, eax
    jnz .user_loop
    mov rcx, rbx
    call FindClose
.exit:
    add rsp, 280h
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    ret
