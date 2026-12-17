#include "InvincibleGameMode.h"

#include "GameFramework/PlayerController.h"
#include "InvincibleHeroCharacter.h"
#include "InvincibleFlightHUD.h"
#include "InvincibleTrainingTarget.h"
#include "Engine/World.h"

AInvincibleGameMode::AInvincibleGameMode()
{
    DefaultPawnClass = AInvincibleHeroCharacter::StaticClass();
    PlayerControllerClass = APlayerController::StaticClass();
    HUDClass = AInvincibleFlightHUD::StaticClass();
    bStartPlayersAsSpectators = false;
}

void AInvincibleGameMode::BeginPlay()
{
    Super::BeginPlay();
    SpawnCombatTrainingTargets();
}

void AInvincibleGameMode::SpawnCombatTrainingTargets()
{
    UWorld* World = GetWorld();
    if (!World)
    {
        return;
    }

    const FVector TargetLocations[] =
    {
        FVector(250.0f, 0.0f, 650.0f),
        FVector(330.0f, 175.0f, 650.0f),
        FVector(330.0f, -175.0f, 650.0f)
    };

    for (const FVector& Location : TargetLocations)
    {
        FActorSpawnParameters SpawnParameters;
        SpawnParameters.SpawnCollisionHandlingOverride =
            ESpawnActorCollisionHandlingMethod::AdjustIfPossibleButAlwaysSpawn;
        World->SpawnActor<AInvincibleTrainingTarget>(
            AInvincibleTrainingTarget::StaticClass(),
            Location, FRotator::ZeroRotator, SpawnParameters);
    }
}
