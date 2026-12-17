#include "InvincibleTrainingTarget.h"

#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "TimerManager.h"
#include "UObject/ConstructorHelpers.h"

AInvincibleTrainingTarget::AInvincibleTrainingTarget()
{
    PrimaryActorTick.bCanEverTick = false;

    TargetMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("TrainingTargetMesh"));
    SetRootComponent(TargetMesh);
    TargetMesh->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
    TargetMesh->SetCollisionObjectType(ECC_WorldDynamic);
    TargetMesh->SetCollisionResponseToAllChannels(ECR_Ignore);
    TargetMesh->SetCollisionResponseToChannel(ECC_Pawn, ECR_Block);
    TargetMesh->SetGenerateOverlapEvents(false);
    TargetMesh->SetCastShadow(false);
    TargetMesh->SetCanEverAffectNavigation(false);

    static ConstructorHelpers::FObjectFinder<UStaticMesh> SphereMesh(
        TEXT("/Engine/BasicShapes/Sphere.Sphere"));
    if (SphereMesh.Succeeded())
    {
        TargetMesh->SetStaticMesh(SphereMesh.Object);
        SetActorScale3D(FVector(1.1f));
    }

    Tags.AddUnique(TEXT("InvincibleTrainingTarget"));
}

void AInvincibleTrainingTarget::BeginPlay()
{
    Super::BeginPlay();
    Health = MaximumHealth;
}

float AInvincibleTrainingTarget::TakeDamage(
    float DamageAmount,
    FDamageEvent const& DamageEvent,
    AController* EventInstigator,
    AActor* DamageCauser)
{
    if (DamageAmount <= 0.0f || IsActorHidden())
    {
        return 0.0f;
    }

    const float AppliedDamage = FMath::Min(Health, DamageAmount);
    Health = FMath::Max(0.0f, Health - AppliedDamage);

    if (Health <= 0.0f)
    {
        TargetMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
        SetActorHiddenInGame(true);
        if (UWorld* World = GetWorld())
        {
            World->GetTimerManager().SetTimer(
                RespawnTimer, this, &AInvincibleTrainingTarget::Respawn,
                RespawnDelaySeconds, false);
        }
    }

    return AppliedDamage;
}

void AInvincibleTrainingTarget::Respawn()
{
    Health = MaximumHealth;
    SetActorHiddenInGame(false);
    TargetMesh->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
}
