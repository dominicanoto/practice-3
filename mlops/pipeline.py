
import argparse
from pathlib import Path

from kfp import compiler, dsl
from kfp.dsl import Input, Metrics, Model, Output


_COMPONENT_DEPENDENCIES = ["scikit-learn==1.5.2", "joblib==1.4.2"]


@dsl.component(
    base_image="python:3.12-slim",
    packages_to_install=_COMPONENT_DEPENDENCIES,
)
def train_iris_model(model: Output[Model], metrics: Output[Metrics]) -> float:
    """Train a RandomForest classifier on the built-in Iris dataset."""
    import joblib
    from sklearn.datasets import load_iris
    from sklearn.ensemble import RandomForestClassifier
    from sklearn.model_selection import train_test_split
    from sklearn.metrics import accuracy_score

    iris = load_iris()
    x_train, x_test, y_train, y_test = train_test_split(
        iris.data,
        iris.target,
        test_size=0.2,
        random_state=42,
        stratify=iris.target,
    )
    classifier = RandomForestClassifier(n_estimators=100, random_state=42)
    classifier.fit(x_train, y_train)
    accuracy = float(accuracy_score(y_test, classifier.predict(x_test)))

    joblib.dump(
        {
            "model": classifier,
            "target_names": iris.target_names.tolist(),
            "feature_names": iris.feature_names,
        },
        model.path,
    )
    model.metadata["framework"] = "scikit-learn"
    model.metadata["model_type"] = "RandomForestClassifier"
    model.metadata["dataset"] = "Iris"
    model.metadata["test_accuracy"] = accuracy
    metrics.log_metric("test_accuracy", accuracy)

    print(f"Dataset: Iris; train_rows={len(x_train)}; test_rows={len(x_test)}")
    print(f"RandomForest test_accuracy={accuracy:.4f}")
    return accuracy


@dsl.component(
    base_image="python:3.12-slim",
    packages_to_install=_COMPONENT_DEPENDENCIES,
)
def predict_iris_species(
    model: Input[Model],
    sepal_length: float,
    sepal_width: float,
    petal_length: float,
    petal_width: float,
) -> str:
    """Load the trained model artifact and classify one Iris flower."""
    import joblib

    saved = joblib.load(model.path)
    features = [[sepal_length, sepal_width, petal_length, petal_width]]
    class_id = int(saved["model"].predict(features)[0])
    species = str(saved["target_names"][class_id])
    print(
        "Input (cm): "
        f"sepal_length={sepal_length}, sepal_width={sepal_width}, "
        f"petal_length={petal_length}, petal_width={petal_width}"
    )
    print(f"Prediction: class_id={class_id}, species={species}")
    return species


@dsl.pipeline(
    name="iris-train-and-predict",
    description=(
        "Train a RandomForest model on Iris, log test accuracy, "
        "then predict one flower species."
    ),
)
def iris_train_and_predict(
    sepal_length: float = 5.1,
    sepal_width: float = 3.5,
    petal_length: float = 1.4,
    petal_width: float = 0.2,
) -> str:
    trained = train_iris_model()
    prediction = predict_iris_species(
        model=trained.outputs["model"],
        sepal_length=sepal_length,
        sepal_width=sepal_width,
        petal_length=petal_length,
        petal_width=petal_width,
    )
    return prediction.output


def compile_pipeline(output_path: Path) -> None:
    output_path.parent.mkdir(parents=True, exist_ok=True)
    compiler.Compiler().compile(
        pipeline_func=iris_train_and_predict,
        package_path=str(output_path),
    )
    print(f"Compiled pipeline: {output_path}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--compile",
        type=Path,
        default=Path(__file__).resolve().parent / "iris-pipeline.yaml",
    )
    compile_pipeline(parser.parse_args().compile)
