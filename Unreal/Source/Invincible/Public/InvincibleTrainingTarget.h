#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "TimerManager.h"
#include "InvincibleTrainingTarget.generated.h"

class UStaticMeshComponent;

/**
 * Lightweight, damageable target used to exercise the first melee gameplay slice.
 * Replace with authored enemy characters and AI before campaign use.
 */
UCLASS()
class INVINCIBLE_API AInvincibleTrainingTarget : public AActor
{
    GENERATED_BODY()

public:
    AInvincibleTrainingTarget();

    virtual float TakeDamage(
        float DamageAmount,
        FDamageEvent const& DamageEvent,
        AController* EventInstigator,
        AActor* DamageCauser) override;

    UFUNCTION(BlueprintPure, Category = "Invincible|Combat")
    float GetHealth() const { return Health; }

protected:
    virtual void BeginPlay() override;

private:
    void Respawn();

    UPROPERTY(VisibleAnywhere, Category = "Invincible|Combat")
    TObjectPtr<UStaticMeshComponent> TargetMesh;

    UPROPERTY(EditDefaultsOnly, Category = "Invincible|Combat", meta = (ClampMin = "1.0"))
    float MaximumHealth = 100.0f;

    UPROPERTY(EditDefaultsOnly, Category = "Invincible|Combat", meta = (ClampMin = "0.1"))
    float RespawnDelaySeconds = 2.5f;

    float Health = 100.0f;
    FTimerHandle RespawnTimer;
};
