# The Ads SDK's WorkManager dependency creates this generated Room database
# reflectively. Preserve its no-argument constructor in optimized release APKs.
# https://github.com/googleads/googleads-mobile-flutter/issues/1444
-keep class androidx.work.impl.WorkDatabase_Impl {
    public <init>();
}
