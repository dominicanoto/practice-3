# Локальний Kubeflow Pipelines: класифікація Iris

Навчальний проєкт розгортає Kubeflow Pipelines (KFP) у локальному кластері Minikube, компілює ML pipeline, запускає його через KFP API та перевіряє стан ресурсів Kubernetes.

## Структура pipeline

Pipeline складається з двох компонентів:

1. `train_iris_model` навчає класифікатор RandomForest на вбудованому наборі Iris. Дані поділяються на навчальну й тестову частини (120/30 рядків). Компонент зберігає модель як артефакт KFP і записує точність у метрики.
2. `predict_iris_species` завантажує артефакт моделі й класифікує квітку за чотирма параметрами: довжиною та шириною чашолистка і пелюстки.

Значення за замовчуванням для прикладу: `5.1`, `3.5`, `1.4`, `0.2` см. Очікуваний результат — `setosa`.

## Вимоги

- Windows із PowerShell
- Docker Engine / Docker Desktop
- Minikube
- `kubectl`
- Git
- Python 3.12 або новіший
- Доступ до мережі для завантаження залежностей, образів контейнерів і маніфестів KFP

Скрипт розгортання запускає Minikube з профілем `practice3`, 6 ГБ пам’яті, 8 CPU і Kubernetes `v1.36.0`.

## Підготовка та запуск

Відкрий PowerShell у кореневій папці проєкту й виконай команди по черзі:

```powershell
.\setup.ps1
.\deploy-kfp.ps1
.\run-pipeline.ps1
.\verify.ps1
```

- `setup.ps1` створює `.venv`, встановлює Python-залежності та компілює `mlops/pipeline.py` у `mlops/iris-pipeline.yaml`.
- `deploy-kfp.ps1` запускає Minikube за потреби, завантажує офіційні маніфести KFP 2.18.3 і розгортає standalone development flavor у namespace `kubeflow`.
- `run-pipeline.ps1` тимчасово відкриває локальний port-forward на порт 3000, надсилає запуск через Python SDK і чекає на його завершення. Успіх позначається як `RUN_STATE=SUCCEEDED`.
- `verify.ps1` збирає відомості про pod’и, контейнери та deployments у папку `evidence/`.

KFP standalone development flavor призначений для локальних експериментів і навчання, не для production. Зовнішній inverse-proxy не встановлюється; доступ до інтерфейсу й API організовано через `kubectl port-forward`.

## Вебінтерфейс Kubeflow

Щоб відкрити інтерфейс після розгортання, запусти port-forward в окремому вікні PowerShell і залиш це вікно відкритим:

```powershell
kubectl --context practice3 -n kubeflow port-forward service/ml-pipeline-ui 3000:80
```

Потім відкрий у браузері <http://127.0.0.1:3000>. Скрипт `run-pipeline.ps1` сам створює та завершує тимчасовий port-forward під час запуску pipeline.

## Перевірка Kubernetes

```powershell
kubectl --context practice3 get pods -A -o wide
kubectl --context practice3 get pods -A --field-selector=status.phase=Running -o wide
kubectl --context practice3 -n kubeflow get deployments -o wide
kubectl --context practice3 -n kubeflow logs <назва-pod> -c main
```

Логи запуску й результати компонентів зберігаються у `evidence/`. Ця папка ігнорується Git, оскільки містить локальні журнали роботи кластера.

## Файли проєкту

- `setup.ps1`, `deploy-kfp.ps1`, `run-pipeline.ps1`, `verify.ps1` — підготовка, розгортання, запуск і перевірка.
- `mlops/pipeline.py` — опис компонентів і pipeline.
- `mlops/submit_pipeline.py` — надсилання pipeline до KFP та очікування результату.
- `mlops/requirements.txt` — залежність Python SDK KFP.
- `mlops/iris-pipeline.yaml` — скомпільоване визначення pipeline; його можна відтворити командою `setup.ps1`.
