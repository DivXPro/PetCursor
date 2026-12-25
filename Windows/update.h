#pragma once
#include "version.inc"
namespace updates {
bool automatic=false;
HANDLE worker=nullptr;
double next=0;
wchar_t readyFile[MAX_PATH+80];
void init(){
    DWORD value=0,len=sizeof value;
    automatic=RegGetValueW(HKEY_CURRENT_USER,audio::key,L"AutoUpdate",RRF_RT_REG_DWORD,nullptr,&value,&len)==ERROR_SUCCESS&&value;
    wchar_t folder[MAX_PATH+1]={};
    if(GetTempPathW(MAX_PATH,folder))
        swprintf(readyFile,MAX_PATH+80,L"%lsPetCursor-%lu-%llu.ready",folder,GetCurrentProcessId(),GetTickCount64());
}
void check(bool manual){
    if(worker||!readyFile[0])return;
    next=now()+86400;
    wchar_t path[MAX_PATH+80],pid[16];
    GetSystemDirectoryW(path,MAX_PATH);
    wcscat(path,L"\\WindowsPowerShell\\v1.0\\powershell.exe");
    swprintf(pid,16,L"%lu",GetCurrentProcessId());
    SetEnvironmentVariableW(L"PET_PID",pid);
    SetEnvironmentVariableW(L"PET_VERSION",version);
    SetEnvironmentVariableW(L"PET_MANUAL",manual?L"1":L"0");
    SetEnvironmentVariableW(L"PET_READY",readyFile);
    STARTUPINFOW info={};info.cb=sizeof info;
    PROCESS_INFORMATION proc={};
    if(CreateProcessW(path,command,nullptr,nullptr,FALSE,CREATE_NO_WINDOW,nullptr,nullptr,&info,&proc)){
        CloseHandle(proc.hThread);worker=proc.hProcess;
    }else if(manual)MessageBoxW(preview,ui(L"无法启动更新程序",L"Could not start the updater"),L"PetCursor",MB_OK);
}
void tick(){
    if(worker){
        if(GetFileAttributesW(readyFile)!=INVALID_FILE_ATTRIBUTES){
            DeleteFileW(readyFile);
            PostQuitMessage(0);
        }else if(WaitForSingleObject(worker,0)==WAIT_OBJECT_0){
            CloseHandle(worker);worker=nullptr;
        }
    }else if(automatic&&now()>=next)check(false);
}
void toggle(){
    automatic=!automatic;
    DWORD value=automatic;
    RegSetKeyValueW(HKEY_CURRENT_USER,audio::key,L"AutoUpdate",REG_DWORD,&value,sizeof value);
    next=0;
}
}
