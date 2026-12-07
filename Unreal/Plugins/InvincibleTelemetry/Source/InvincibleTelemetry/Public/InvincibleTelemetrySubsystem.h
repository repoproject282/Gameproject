#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "InvincibleTelemetrySubsystem.generated.h"

class AActor;

UCLASS()
class INVINCIBLETELEMETRY_API UInvincibleTelemetrySubsystem : public UTickableWorldSubsystem
{
    GENERATED_BODY()

public:
    virtual void Initialize(FSubsystemCollectionBase& Collection) override;
    virtual void Deinitialize() override;
    virtual void Tick(float DeltaTime) override;
    virtual TStatId GetStatId() const override;
    virtual bool IsTickable() const override;

    UFUNCTION(BlueprintCallable, Category = "Invincible|QA")
    void StartCapture();

    UFUNCTION(BlueprintCallable, Category = "Invincible|QA")
    void StopCapture();

    UFUNCTION(BlueprintCallable, Category = "Invincible|QA")
    void SetHeroActor(AActor* Hero);

    UFUNCTION(BlueprintCallable, Category = "Invincible|QA")
    void RecordEvent(FName EventName, AActor* InstigatorActor, AActor* TargetActor);

private:
    void TryFindHeroActor();
    static FString EscapeJson(const FString& Value);

    TWeakObjectPtr<AActor> HeroActor;
    FString OutputPath;
    FString CsvBuffer;
    FString EventBuffer;
    float CaptureDurationSeconds = 12.0f;
    double CaptureStartSeconds = 0.0;
    double NextHeroSearchSeconds = 0.0;
    bool bCaptureRequested = false;
    bool bCapturing = false;
};
