import java.io.IOException;

import org.apache.hadoop.io.LongWritable;
import org.apache.hadoop.io.Text;
import org.apache.hadoop.mapreduce.Reducer;

/**
 * Reducer compartilhado por Q1, Q2 e Q3: soma os valores de cada chave.
 *
 * Como a soma é associativa e comutativa, a mesma classe também serve de
 * combinador (combiner): ela soma parcialmente na saída de cada map, antes do
 * shuffle, e reduz o volume de dados enviado pela rede.
 */
public class SomaReducer extends Reducer<Text, LongWritable, Text, LongWritable> {

    private final LongWritable total = new LongWritable();

    @Override
    protected void reduce(Text chave, Iterable<LongWritable> valores, Context ctx)
            throws IOException, InterruptedException {
        long soma = 0;
        for (LongWritable v : valores) {
            soma += v.get();
        }
        total.set(soma);
        ctx.write(chave, total);
    }
}
