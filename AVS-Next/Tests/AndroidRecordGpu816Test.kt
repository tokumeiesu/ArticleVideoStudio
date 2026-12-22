fun main() {
    var calls=0
    check(AvsAndroidGpuAdmission816.prepare(null){calls++;19L}==null)
    check(AvsAndroidGpuAdmission816.prepare(""){calls++;19L}?.owner==0L)
    check(AvsAndroidGpuAdmission816.prepare("漢".repeat(800_000)){calls++;19L}==null)
    check(calls==0)
    check(AvsAndroidGpuAdmission816.prepare("{}"){calls++;0L}==null)
    check(AvsAndroidGpuAdmission816.prepare("{}"){calls++;error("unsupported GPU import")}==null)
    check(AvsAndroidGpuAdmission816.prepare("{}"){calls++;throw UnsatisfiedLinkError("not linked")}==null)
    val ready=AvsAndroidGpuAdmission816.prepare("a日本語"){calls++;check(it.decodeToString()=="a日本語");19L}
    check(ready?.owner==19L&&ready.request=="a日本語"&&calls==4)
    println("Android GPU admission: blank, UTF-8 bound, rejection and prepared-resource ownership")
}
