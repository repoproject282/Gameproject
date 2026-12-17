using UnrealBuildTool;

public class Invincible : ModuleRules
{
    public Invincible(ReadOnlyTargetRules Target) : base(Target)
    {
        PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
        PublicDependencyModuleNames.AddRange(new string[]
        {
            "Core",
            "CoreUObject",
            "Engine",
            "InputCore",
            "EnhancedInput"
        });
        PrivateDependencyModuleNames.AddRange(new string[] { });
    }
}
