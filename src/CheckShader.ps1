param(
    [Parameter(Mandatory=$true)][string]$Shader,
    [Parameter(Mandatory=$true)][string]$ResultPath,
    [Parameter(Mandatory=$true)][string]$Token
)
$ErrorActionPreference = 'Stop'
try {
    $shaderPath = (Resolve-Path -LiteralPath $Shader).ProviderPath
    $data = [IO.File]::ReadAllBytes($shaderPath)
    if ($data.Length -gt 70000) { throw 'Unexpectedly large shader.' }
    $src = @'
using System;
using System.Runtime.InteropServices;
public static class DeepSkyCompiler {
    [DllImport("d3dcompiler_47.dll", ExactSpelling=true, CallingConvention=CallingConvention.StdCall)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
    private static extern int D3DCompile(byte[] pSrcData, UIntPtr SrcDataSize,
        [MarshalAs(UnmanagedType.LPStr)] string pSourceName, IntPtr pDefines, IntPtr pInclude,
        [MarshalAs(UnmanagedType.LPStr)] string pEntrypoint, [MarshalAs(UnmanagedType.LPStr)] string pTarget,
        uint Flags1, uint Flags2, out IntPtr ppCode, out IntPtr ppErrorMsgs);
    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate IntPtr BlobPointer(IntPtr self);
    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate UIntPtr BlobSize(IntPtr self);
    private static T Get<T>(IntPtr obj, int index) where T: class {
        IntPtr vtable = Marshal.ReadIntPtr(obj);
        return Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(vtable, index * IntPtr.Size), typeof(T)) as T;
    }
    public static string Check(byte[] source, string name) {
        IntPtr code = IntPtr.Zero, err = IntPtr.Zero;
        try {
            int hr = D3DCompile(source, new UIntPtr((uint)source.Length), name, IntPtr.Zero, IntPtr.Zero,
                "main", "ps_5_0", 0, 0, out code, out err);
            string messages = err == IntPtr.Zero ? "" : Marshal.PtrToStringAnsi(Get<BlobPointer>(err,3)(err));
            if (hr < 0 || code == IntPtr.Zero)
                throw new Exception("D3DCompile 0x" + hr.ToString("X8") + ": " + messages);
            return "Compiled " + Get<BlobSize>(code,4)(code).ToUInt64() + " bytes. " + messages;
        } finally {
            if (code != IntPtr.Zero) Marshal.Release(code);
            if (err != IntPtr.Zero) Marshal.Release(err);
        }
    }
}
'@
    Add-Type -TypeDefinition $src -Language CSharp
    Write-Host ("{0}: {1}" -f [IO.Path]::GetFileName($shaderPath), [DeepSkyCompiler]::Check($data,[IO.Path]::GetFileName($shaderPath)))
    # Only emit success after D3DCompile returns valid bytecode.
    if ($Token -notmatch '^[0-9a-f]{32}$') { throw 'Invalid result token.' }
    if (Test-Path -LiteralPath $ResultPath) { throw 'Result file already exists.' }
    [IO.File]::WriteAllText($ResultPath,$Token)
    exit 0
} catch {
    Write-Host ("SHADER CHECK FAILED: " + $_.Exception.Message) -ForegroundColor Red
    exit 1
}
