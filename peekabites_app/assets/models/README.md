# On-device food model

- `food_classifier.tflite` is Google's AIY Vision Kit **Dish Classifier**
  (`aiy/vision/classifier/food_V1`), a quantized MobileNet model that predicts
  one of 2,024 classes (background plus 2,023 dishes).
- Model page: <https://tfhub.dev/google/aiy/vision/classifier/food_V1/1>
  (mirrored at <https://kaggle.com/models/google/aiy/tfLite/vision-classifier-food-v1>).
- License: [Apache License 2.0](https://www.apache.org/licenses/LICENSE-2.0).
- `food_labels.txt` lists the model's output classes in tensor order. The first
  label, `__background__`, is filtered out before predictions reach the UI.

The model runs entirely on the device. No photo or label is sent to Google.
