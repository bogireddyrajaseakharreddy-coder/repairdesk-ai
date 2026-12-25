/** Multinomial Naive Bayes text classifier. Small enough to read, store as JSON and explain. */
public with sharing class TriageModel {
    public class LabelStats {
        public Integer docs = 0;
        public Integer total = 0;
        public Map<String, Integer> counts = new Map<String, Integer>();
    }
    public class Prediction {
        public String label;
        public Double confidence = 0;
    }

    private static final Double ALPHA = 0.3;
    private static final Set<String> STOP_WORDS = new Set<String>(
        'a an the and or of to in on at is are was it its i my me we our you have has had be been this that with for from as so'.split(' ')
    );

    public Integer docs = 0;
    public Map<String, LabelStats> labels = new Map<String, LabelStats>();
    private transient Set<String> vocabulary;

    public static String clean(String text) {
        return (text == null ? '' : text).toLowerCase()
            .replaceAll('[\'\u2019]', '')
            .replaceAll('[^a-z0-9]+', ' ')
            .trim();
    }

    public static List<String> tokens(String text) {
        List<String> words = new List<String>();
        for (String word : clean(text).split(' ')) {
            if (word.length() < 2 || STOP_WORDS.contains(word)) {
                continue;
            }
            if (word.length() > 3 && word.endsWith('s') && !word.endsWith('ss')) {
                word = word.left(word.length() - 1);
            }
            words.add(word);
        }
        List<String> result = new List<String>(words);
        for (Integer i = 1; i < words.size(); i++) {
            result.add(words[i - 1] + '_' + words[i]);
        }
        return result;
    }

    public void learn(String label, String text) {
        docs++;
        if (!labels.containsKey(label)) {
            labels.put(label, new LabelStats());
        }
        LabelStats stats = labels.get(label);
        stats.docs++;
        for (String token : tokens(text)) {
            stats.total++;
            Integer seen = stats.counts.get(token);
            stats.counts.put(token, seen == null ? 1 : seen + 1);
        }
        vocabulary = null;
    }

    public Prediction predict(String text) {
        Prediction result = new Prediction();
        if (labels.isEmpty()) {
            return result;
        }
        Set<String> known = getVocabulary();
        List<String> useful = new List<String>();
        for (String token : tokens(text)) {
            if (known.contains(token)) {
                useful.add(token);
            }
        }
        Map<String, Double> scores = new Map<String, Double>();
        Double best;
        for (String label : labels.keySet()) {
            LabelStats stats = labels.get(label);
            Double score = Math.log(Double.valueOf(stats.docs) / docs);
            Double divisor = stats.total + ALPHA * known.size();
            for (String token : useful) {
                Integer seen = stats.counts.get(token);
                score += Math.log(((seen == null ? 0 : seen) + ALPHA) / divisor);
            }
            scores.put(label, score);
            if (best == null || score > best) {
                best = score;
                result.label = label;
            }
        }
        if (useful.isEmpty()) {
            return result; // Nothing recognised, so confidence stays 0 and a person decides.
        }
        Double sum = 0;
        for (Double score : scores.values()) {
            sum += Math.exp(score - best);
        }
        result.confidence = 1 / sum;
        return result;
    }

    /** Drops words seen only once per label, to keep a large model inside the field limit. */
    public void prune() {
        for (LabelStats stats : labels.values()) {
            for (String token : new List<String>(stats.counts.keySet())) {
                if (stats.counts.get(token) < 2) {
                    stats.total -= stats.counts.remove(token);
                }
            }
        }
        vocabulary = null;
    }

    private Set<String> getVocabulary() {
        if (vocabulary == null) {
            vocabulary = new Set<String>();
            for (LabelStats stats : labels.values()) {
                vocabulary.addAll(stats.counts.keySet());
            }
        }
        return vocabulary;
    }
}
