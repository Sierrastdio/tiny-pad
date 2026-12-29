// tiny_pad.S - Windows x64 어셈블리 메모장 (CRT 없음, Win32 API만 사용)
// 빌드: sh build.sh  (메뉴·단축키·한글 문구는 tiny_pad.rc)
#define WM_CREATE        0x0001
#define WM_DESTROY       0x0002
#define WM_SIZE          0x0005
#define WM_SETFOCUS      0x0007
#define WM_CLOSE         0x0010
#define WM_QUERYENDSESSION 0x0011
#define WM_COMMAND       0x0111
#define EM_SETSEL        0x00B1
#define EM_GETMODIFY     0x00B8
#define EM_SETMODIFY     0x00B9
#define CP_UTF8          65001
#define MAX_FILE         0x4000000   // 64MB. ponytail: 통째로 메모리에 올림, 더 크면 EDIT 대신 다른 뷰 필요
#define PATH_CHARS       32768
#define WM_SETFONT       0x0030
#define EM_SETLIMITTEXT  0x00C5
#define IDC_ARROW        32512
#define DEFAULT_GUI_FONT 17
#define WS_MAIN          0x10CF0000  // WS_OVERLAPPEDWINDOW | WS_VISIBLE
#define WS_EDIT          0x50201044  // CHILD|VISIBLE|VSCROLL|MULTILINE|AUTOVSCROLL|WANTRETURN

.intel_syntax noprefix

.section .rdata,"dr"
.balign 2
className: .string16 "TinyAsmPadClass"
winTitle:  .string16 "Tiny ASM Pad (x64)"
editClass: .string16 "EDIT"
defExt:    .string16 "txt"
filter:    .string16 "*.txt"
           .string16 "*.txt"
           .string16 "*.*"
           .string16 "*.*"
emptyStr:  .short 0

.data
.balign 8
ofn:                                    // OPENFILENAMEW (152바이트)
    .quad 152, 0, 0, filter, 0          // lStructSize, hwndOwner(+8), hInstance, lpstrFilter, custom
    .long 0, 1                          // nMaxCustFilter, nFilterIndex
    .quad gTmp, PATH_CHARS, 0, 0, 0, 0  // lpstrFile(+48), nMaxFile, title, maxTitle, dir, caption
    .long 0, 0                          // Flags(+96), offsets
    .quad defExt, 0, 0, 0, 0, 0

.bss
.balign 16
hInst: .skip 8
hEdit: .skip 8
wndcls: .skip 80                        // WNDCLASSEXW
message: .skip 48                       // MSG
hMain: .skip 8
hAccel: .skip 8
gSize: .skip 8
gBytes: .skip 8
gPath: .skip PATH_CHARS*2               // 현재 파일 (비어 있으면 새 문서)
gTmp: .skip PATH_CHARS*2                // 대화상자에서 고른 경로, 성공해야 gPath로 확정
strBuf: .skip 512

.text
.globl start
start:
    push rbp
    mov  rbp, rsp
    and  rsp, -16
    sub  rsp, 96                        // 32(shadow) + 64(스택 인자 8개)

    xor  ecx, ecx
    call GetModuleHandleW
    mov  hInst[rip], rax

    xor  ecx, ecx
    mov  edx, IDC_ARROW
    call LoadCursorW

    lea  rcx, wndcls[rip]
    mov  dword ptr [rcx], 80            // cbSize
    mov  dword ptr [rcx + 4], 3         // CS_HREDRAW | CS_VREDRAW
    lea  rdx, WndProc[rip]
    mov  [rcx + 8], rdx                 // lpfnWndProc
    mov  rdx, hInst[rip]
    mov  [rcx + 24], rdx                // hInstance
    mov  [rcx + 40], rax                // hCursor
    mov  qword ptr [rcx + 48], 6        // COLOR_WINDOW + 1
    mov  qword ptr [rcx + 56], 1        // lpszMenuName = 리소스 1
    lea  rdx, className[rip]
    mov  [rcx + 64], rdx                // lpszClassName
    call RegisterClassExW

    mov  eax, 0x80000000                // CW_USEDEFAULT
    mov  [rsp + 32], rax                // X
    mov  [rsp + 40], rax                // Y
    mov  qword ptr [rsp + 48], 640      // Width
    mov  qword ptr [rsp + 56], 420      // Height
    mov  qword ptr [rsp + 64], 0        // hWndParent
    mov  qword ptr [rsp + 72], 0        // hMenu
    mov  rax, hInst[rip]
    mov  [rsp + 80], rax                // hInstance
    mov  qword ptr [rsp + 88], 0        // lpParam
    xor  ecx, ecx
    lea  rdx, className[rip]
    lea  r8, winTitle[rip]
    mov  r9d, WS_MAIN
    call CreateWindowExW
    test rax, rax
    jz   .Lexit

    mov  rcx, hInst[rip]
    mov  edx, 1
    call LoadAcceleratorsW
    mov  hAccel[rip], rax

.Lloop:
    lea  rcx, message[rip]
    xor  edx, edx
    xor  r8d, r8d
    xor  r9d, r9d
    call GetMessageW
    cmp  eax, 0
    jle  .Lexit
    mov  rcx, hMain[rip]
    mov  rdx, hAccel[rip]
    lea  r8, message[rip]
    call TranslateAcceleratorW
    test eax, eax
    jnz  .Lloop
    lea  rcx, message[rip]
    call TranslateMessage
    lea  rcx, message[rip]
    call DispatchMessageW
    jmp  .Lloop

.Lexit:
    xor  ecx, ecx
    call ExitProcess

// rcx=hwnd, edx=uMsg, r8=wParam, r9=lParam
WndProc:
    push rbp
    mov  rbp, rsp
    sub  rsp, 96
    cmp  edx, WM_CREATE
    je   .Lcreate
    cmp  edx, WM_SIZE
    je   .Lsize
    cmp  edx, WM_SETFOCUS
    je   .Lfocus
    cmp  edx, WM_DESTROY
    je   .Ldestroy
    cmp  edx, WM_COMMAND
    je   .Lcommand
    cmp  edx, WM_CLOSE
    je   .Lclose
    cmp  edx, WM_QUERYENDSESSION
    je   .Lendsession
    call DefWindowProcW
    leave
    ret

.Lcommand:
    movzx eax, r8w
    cmp  eax, 101
    je   .Lnew
    cmp  eax, 102
    je   .Lopen
    cmp  eax, 103
    je   .Lsave
    cmp  eax, 104
    je   .Lsaveas
    cmp  eax, 105
    je   .Lclose
    cmp  eax, 106
    je   .Lselall
    cmp  eax, 0x300                     // 편집 메뉴 ID = WM_CUT/COPY/PASTE/UNDO 메시지 번호
    jb   .Lzero
    cmp  eax, 0x304
    ja   .Lzero
    mov  edx, eax
    xor  r8d, r8d
    xor  r9d, r9d
    jmp  .Ltoedit
.Lselall:
    mov  edx, EM_SETSEL
    xor  r8d, r8d
    mov  r9, -1
.Ltoedit:
    mov  rcx, hEdit[rip]
    call SendMessageW
    jmp  .Lzero
.Lnew:
    call ConfirmDiscard
    test eax, eax
    jz   .Lzero
    mov  rcx, hEdit[rip]
    lea  rdx, emptyStr[rip]
    call SetWindowTextW
    mov  word ptr gTmp[rip], 0
    call Adopt
    jmp  .Lzero
.Lopen:
    call ConfirmDiscard
    test eax, eax
    jz   .Lzero
    xor  ecx, ecx
    call AskPath
    test eax, eax
    jz   .Lzero
    call LoadFile
    jmp  .Lzero
.Lsave:
    xor  ecx, ecx
    call SaveFile
    jmp  .Lzero
.Lsaveas:
    mov  ecx, 1
    call SaveFile
    jmp  .Lzero

.Lclose:
    call ConfirmDiscard
    test eax, eax
    jz   .Lzero
    mov  rcx, hMain[rip]
    call DestroyWindow
    jmp  .Lzero

.Lendsession:                           // 로그오프·종료 때도 저장 여부 확인
    call ConfirmDiscard
    leave
    ret

.Lcreate:
    mov  hMain[rip], rcx
    mov  [rsp + 64], rcx                // hWndParent
    xor  eax, eax
    mov  [rsp + 32], rax                // 위치·크기 0 (WM_SIZE에서 조정)
    mov  [rsp + 40], rax
    mov  [rsp + 48], rax
    mov  [rsp + 56], rax
    mov  qword ptr [rsp + 72], 1        // Child ID
    mov  rax, hInst[rip]
    mov  [rsp + 80], rax
    mov  qword ptr [rsp + 88], 0
    xor  ecx, ecx
    lea  rdx, editClass[rip]
    xor  r8d, r8d
    mov  r9d, WS_EDIT
    call CreateWindowExW
    mov  hEdit[rip], rax

    mov  ecx, DEFAULT_GUI_FONT
    call GetStockObject
    mov  rcx, hEdit[rip]
    mov  edx, WM_SETFONT
    mov  r8, rax
    mov  r9d, 1
    call SendMessageW

    mov  rcx, hEdit[rip]                // 글자 수 제한 해제
    mov  edx, EM_SETLIMITTEXT
    xor  r8d, r8d
    xor  r9d, r9d
    call SendMessageW
    jmp  .Lzero

.Lsize:
    mov  rcx, hEdit[rip]
    test rcx, rcx
    jz   .Lzero
    mov  eax, r9d
    movzx r9d, ax                       // Width
    shr  eax, 16                        // Height
    xor  edx, edx
    xor  r8d, r8d
    mov  [rsp + 32], rax
    mov  qword ptr [rsp + 40], 1        // bRepaint
    call MoveWindow
    jmp  .Lzero

.Lfocus:
    mov  rcx, hEdit[rip]
    test rcx, rcx
    jz   .Lzero
    call SetFocus
    jmp  .Lzero

.Ldestroy:
    xor  ecx, ecx
    call PostQuitMessage

.Lzero:
    xor  eax, eax
    leave
    ret

// ecx=문자열 ID, edx=MessageBox 플래그 -> eax=누른 버튼
Say:
    push rbp
    mov  rbp, rsp
    sub  rsp, 32
    mov  [rbp + 24], edx
    mov  edx, ecx
    mov  rcx, hInst[rip]
    lea  r8, strBuf[rip]
    mov  r9d, 256
    call LoadStringW
    mov  rcx, hMain[rip]
    lea  rdx, strBuf[rip]
    lea  r8, winTitle[rip]
    mov  r9d, [rbp + 24]
    call MessageBoxW
    leave
    ret

// 저장 안 한 내용이 있으면 묻는다 -> eax=1 계속, 0 취소
ConfirmDiscard:
    push rbp
    mov  rbp, rsp
    sub  rsp, 32
    mov  rcx, hEdit[rip]
    mov  edx, EM_GETMODIFY
    xor  r8d, r8d
    xor  r9d, r9d
    call SendMessageW
    test eax, eax
    jz   1f
    mov  ecx, 1
    mov  edx, 0x33                      // MB_YESNOCANCEL | MB_ICONWARNING
    call Say
    cmp  eax, 7                         // IDNO
    je   1f
    cmp  eax, 6                         // IDYES
    jne  2f
    xor  ecx, ecx
    call SaveFile
    leave
    ret
1:  mov  eax, 1
    leave
    ret
2:  xor  eax, eax
    leave
    ret

// ecx=0 열기, 1 저장 -> eax!=0 이면 gTmp에 경로
AskPath:
    push rbp
    mov  rbp, rsp
    sub  rsp, 32
    mov  rax, hMain[rip]
    mov  ofn[rip + 8], rax
    test ecx, ecx
    jnz  1f
    mov  word ptr gTmp[rip], 0
    mov  dword ptr ofn[rip + 96], 0x8180C   // EXPLORER|FILEMUSTEXIST|PATHMUSTEXIST|NOCHANGEDIR|HIDEREADONLY
    lea  rcx, ofn[rip]
    call GetOpenFileNameW
    leave
    ret
1:  lea  rcx, gTmp[rip]
    lea  rdx, gPath[rip]
    call lstrcpyW
    mov  dword ptr ofn[rip + 96], 0x8080E   // EXPLORER|PATHMUSTEXIST|NOCHANGEDIR|HIDEREADONLY|OVERWRITEPROMPT
    lea  rcx, ofn[rip]
    call GetSaveFileNameW
    leave
    ret

// gTmp를 현재 파일로 확정: 제목 갱신, 수정 표시 해제
Adopt:
    push rbp
    mov  rbp, rsp
    sub  rsp, 32
    lea  rcx, gPath[rip]
    lea  rdx, gTmp[rip]
    call lstrcpyW
    lea  rdx, gPath[rip]
    lea  rax, winTitle[rip]
    cmp  word ptr [rdx], 0
    cmove rdx, rax
    mov  rcx, hMain[rip]
    call SetWindowTextW
    mov  rcx, hEdit[rip]
    mov  edx, EM_SETMODIFY
    xor  r8d, r8d
    xor  r9d, r9d
    call SendMessageW
    leave
    ret

// ecx=1 이면 항상 경로를 묻는다. UTF-8로 저장 -> eax=1 성공, 0 취소/실패
SaveFile:
    push rbp
    mov  rbp, rsp
    sub  rsp, 112
    mov  [rbp - 8], rbx
    mov  [rbp - 16], rsi
    mov  [rbp - 24], rdi
    xor  ebx, ebx
    test ecx, ecx
    jnz  1f
    cmp  word ptr gPath[rip], 0
    je   1f
    lea  rcx, gTmp[rip]
    lea  rdx, gPath[rip]
    call lstrcpyW
    jmp  2f
1:  mov  ecx, 1
    call AskPath
    test eax, eax
    jz   .Lsv_ret
2:  mov  rcx, hEdit[rip]
    call GetWindowTextLengthW
    mov  esi, eax                       // 글자 수
    lea  rdx, [rsi + rsi*4 + 16]        // UTF-16(2n+2) + UTF-8(최대 3n)
    xor  ecx, ecx
    call GlobalAlloc
    test rax, rax
    jz   .Lsv_fail
    mov  rbx, rax
    lea  rdi, [rbx + rsi*2 + 2]
    mov  rcx, hEdit[rip]
    mov  rdx, rbx
    lea  r8d, [rsi + 1]
    call GetWindowTextW
    cmp  eax, esi
    jne  .Lsv_fail
    xor  eax, eax
    test esi, esi
    jz   3f
    mov  ecx, CP_UTF8
    xor  edx, edx
    mov  r8, rbx
    mov  r9d, esi
    mov  [rsp + 32], rdi
    lea  eax, [rsi + rsi*2]
    mov  [rsp + 40], rax
    mov  qword ptr [rsp + 48], 0
    mov  qword ptr [rsp + 56], 0
    call WideCharToMultiByte
    test eax, eax
    jz   .Lsv_fail
3:  mov  esi, eax                       // 바이트 수. 변환이 끝난 뒤에야 파일을 비운다
    lea  rcx, gTmp[rip]
    mov  edx, 0x40000000                // GENERIC_WRITE
    xor  r8d, r8d
    xor  r9d, r9d
    mov  qword ptr [rsp + 32], 2        // CREATE_ALWAYS
    mov  qword ptr [rsp + 40], 0x80
    mov  qword ptr [rsp + 48], 0
    call CreateFileW
    cmp  rax, -1
    je   .Lsv_fail
    mov  [rbp - 32], rax
    mov  rcx, rax
    mov  rdx, rdi
    mov  r8d, esi
    lea  r9, gBytes[rip]
    mov  qword ptr [rsp + 32], 0
    call WriteFile
    mov  edi, eax
    mov  rcx, [rbp - 32]
    call CloseHandle
    test edi, edi
    jz   .Lsv_fail
    cmp  dword ptr gBytes[rip], esi
    jne  .Lsv_fail
    call Adopt
    mov  esi, 1
    jmp  .Lsv_free
.Lsv_fail:
    mov  ecx, 4
    mov  edx, 0x10
    call Say
    xor  esi, esi
.Lsv_free:
    mov  rcx, rbx
    call GlobalFree
    mov  eax, esi
.Lsv_ret:
    mov  rbx, [rbp - 8]
    mov  rsi, [rbp - 16]
    mov  rdi, [rbp - 24]
    leave
    ret

// gTmp 파일을 연다. UTF-8 / UTF-16LE(BOM) / 시스템 코드페이지(한국어 = CP949)
LoadFile:
    push rbp
    mov  rbp, rsp
    sub  rsp, 96
    mov  [rbp - 8], rbx
    mov  [rbp - 16], rsi
    mov  [rbp - 24], rdi
    xor  ebx, ebx
    lea  rcx, gTmp[rip]
    mov  edx, 0x80000000                // GENERIC_READ
    mov  r8d, 3                         // 읽기·쓰기 공유
    xor  r9d, r9d
    mov  qword ptr [rsp + 32], 3        // OPEN_EXISTING
    mov  qword ptr [rsp + 40], 0
    mov  qword ptr [rsp + 48], 0
    call CreateFileW
    cmp  rax, -1
    je   .Lld_fail
    mov  rdi, rax                       // 파일 핸들
    mov  rcx, rax
    lea  rdx, gSize[rip]
    call GetFileSizeEx
    test eax, eax
    jz   .Lld_close
    mov  rsi, gSize[rip]
    cmp  rsi, MAX_FILE
    ja   .Lld_close
    imul rdx, rsi, 7                    // 원본 n + UTF-16 2n + CRLF 변환 4n
    add  rdx, 64
    xor  ecx, ecx
    call GlobalAlloc
    test rax, rax
    jz   .Lld_close
    mov  rbx, rax
    mov  rcx, rdi
    mov  rdx, rbx
    mov  r8d, esi
    lea  r9, gBytes[rip]
    mov  qword ptr [rsp + 32], 0
    call ReadFile
    mov  [rbp - 32], eax
    mov  rcx, rdi
    call CloseHandle
    cmp  dword ptr [rbp - 32], 0
    je   .Lld_fail
    cmp  dword ptr gBytes[rip], esi
    jne  .Lld_fail

    lea  rdi, [rbx + rsi + 16]          // UTF-16 버퍼
    and  rdi, -2
    mov  [rbp - 40], rdi
    lea  rax, [rdi + rsi*2 + 8]
    mov  [rbp - 48], rax                // CRLF 변환 결과
    mov  rdi, rbx                       // 디코딩할 위치
    cmp  esi, 2
    jb   2f
    cmp  word ptr [rdi], 0xFEFF
    jne  1f
    test esi, 1
    jnz  .Lld_nottext
    add  rdi, 2
    mov  [rbp - 40], rdi
    lea  eax, [rsi - 2]
    shr  eax, 1
    jmp  4f
1:  cmp  esi, 3
    jb   2f
    cmp  word ptr [rdi], 0xBBEF
    jne  2f
    cmp  byte ptr [rdi + 2], 0xBF
    jne  2f
    add  rdi, 3
    sub  esi, 3
2:  xor  eax, eax
    test esi, esi
    jz   4f
    mov  ecx, CP_UTF8
    call .Ldecode
    test eax, eax
    jnz  4f
    xor  ecx, ecx                       // CP_ACP
    call .Ldecode
    test eax, eax
    jz   .Lld_nottext

4:  mov  ecx, eax                       // 줄바꿈을 CRLF로 통일, NUL이 있으면 거부
    mov  rsi, [rbp - 40]
    mov  rdi, [rbp - 48]
5:  test ecx, ecx
    jz   8f
    dec  ecx
    lodsw
    test ax, ax
    jz   .Lld_nottext
    cmp  ax, 10
    je   7f
    cmp  ax, 13
    je   6f
    stosw
    jmp  5b
6:  test ecx, ecx
    jz   7f
    cmp  word ptr [rsi], 10
    jne  7f
    add  rsi, 2
    dec  ecx
7:  mov  eax, 0x000A000D
    stosd
    jmp  5b
8:  mov  word ptr [rdi], 0
    mov  rcx, hEdit[rip]
    mov  rdx, [rbp - 48]
    call SetWindowTextW
    test eax, eax
    jz   .Lld_fail
    call Adopt
    jmp  .Lld_free

.Lld_close:
    mov  rcx, rdi
    call CloseHandle
.Lld_fail:
    mov  ecx, 2
    jmp  9f
.Lld_nottext:
    mov  ecx, 3
9:  mov  edx, 0x10
    call Say
.Lld_free:
    mov  rcx, rbx
    call GlobalFree
    mov  rbx, [rbp - 8]
    mov  rsi, [rbp - 16]
    mov  rdi, [rbp - 24]
    leave
    ret

// ecx=코드페이지, rdi=원본, esi=바이트 수, [rbp-40]=출력 -> eax=글자 수, 잘못된 바이트가 있으면 0
.Ldecode:
    sub  rsp, 56
    mov  edx, 8                         // MB_ERR_INVALID_CHARS
    mov  r8, rdi
    mov  r9d, esi
    mov  rax, [rbp - 40]
    mov  [rsp + 32], rax
    mov  [rsp + 40], rsi
    call MultiByteToWideChar
    add  rsp, 56
    ret
